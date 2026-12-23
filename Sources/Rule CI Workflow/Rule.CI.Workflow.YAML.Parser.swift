#if Command
    import Lexer
    package import Rule
    import Text
    import YAML

    extension Rule.CI.Workflow.YAML {
        package struct Parser {
            private let events: [YAML.Serialization.Event]
            private var index: Int = 0
            private var anchors: [String: Rule.CI.Workflow.YAML.Node] = [:]

            private init(_ events: [YAML.Serialization.Event]) {
                self.events = events
            }
        }
    }

    extension Rule.CI.Workflow.YAML.Parser {
        package static func parse(_ text: String) throws(Rule.CI.Workflow.YAML.Error) -> Rule.CI.Workflow.YAML.Node {
            let normalized = text.replacing("\r\n", with: "\n").replacing("\r", with: "\n")
            let stream: YAML.Serialization.Stream
            do throws(YAML.Parse.Error) {
                stream = try YAML.Parse.events(normalized)
            } catch {
                throw Self.mapped(error)
            }
            var parser = Self(stream.events)
            return try parser.document()
        }

        private mutating func document() throws(Rule.CI.Workflow.YAML.Error) -> Rule.CI.Workflow.YAML.Node {
            while let event = peek {
                switch event {
                case .streamStart, .documentStart:
                    index += 1

                case .documentEnd, .streamEnd:
                    return .null

                default:
                    return try node()
                }
            }
            return .null
        }

        private mutating func node() throws(Rule.CI.Workflow.YAML.Error) -> Rule.CI.Workflow.YAML.Node {
            guard let event = next() else {
                throw .unsupported(line: 1, construct: "unexpected end of YAML stream")
            }
            switch event {
            case .scalar(let content, let anchor, _, let style, _):
                let value: Rule.CI.Workflow.YAML.Node =
                    style == .plain
                    ? Rule.CI.Workflow.YAML.Resolver.resolve(content)
                    : .text(content)
                if let anchor { anchors[anchor.name] = value }
                return value

            case .alias(let anchor, let mark):
                guard let target = anchors[anchor.name] else {
                    throw .unsupported(line: Int(mark.location.line.underlying), construct: "undefined alias '*\(anchor.name)'")
                }
                return target

            case .sequenceStart(let anchor, _, _, _):
                var elements: [Rule.CI.Workflow.YAML.Node] = []
                while let current = peek {
                    if case .sequenceEnd = current {
                        index += 1
                        let value = Rule.CI.Workflow.YAML.Node.sequence(elements)
                        if let anchor { anchors[anchor.name] = value }
                        return value
                    }
                    elements.append(try node())
                }
                throw .unsupported(line: 1, construct: "unterminated sequence")

            case .mappingStart(let anchor, _, _, _):
                var entries: [Rule.CI.Workflow.YAML.Mapping.Entry] = []
                while let current = peek {
                    if case .mappingEnd = current {
                        index += 1
                        let value = Rule.CI.Workflow.YAML.Node.mapping(Rule.CI.Workflow.YAML.Mapping(entries))
                        if let anchor { anchors[anchor.name] = value }
                        return value
                    }
                    let key = try node()
                    let value = try node()
                    entries.append((key: key, value: value))
                }
                throw .unsupported(line: 1, construct: "unterminated mapping")

            case .streamStart, .streamEnd, .documentStart, .documentEnd, .sequenceEnd, .mappingEnd:
                throw .unsupported(line: 1, construct: "unexpected YAML event")
            }
        }

        private var peek: YAML.Serialization.Event? {
            index < events.count ? events[index] : nil
        }

        private mutating func next() -> YAML.Serialization.Event? {
            guard index < events.count else { return nil }
            defer { index += 1 }
            return events[index]
        }

        private static func mapped(_ error: YAML.Parse.Error) -> Rule.CI.Workflow.YAML.Error {
            switch error {
            case .keyLimit(let mark),
                .invalidEncoding(let mark),
                .unexpectedCharacter(_, let mark),
                .unexpectedEnd(let mark),
                .trailingContent(let mark),
                .invalidIndentation(let mark),
                .tabIndentation(let mark),
                .duplicateDirective(let mark),
                .unsupportedVersion(_, let mark),
                .undefinedHandle(_, let mark),
                .invalidTag(let mark):
                .unsupported(line: Int(mark.location.line.underlying), construct: "\(error)")

            case .inputLimit, .eventLimit, .depthLimit, .scalarLimit:
                .unsupported(line: 1, construct: "\(error)")
            }
        }
    }
#endif
