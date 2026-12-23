#if Command
    package import Rule

    extension Rule.Conformance {
        package struct Subject: Sendable, Hashable {
            package let name: Swift.String
            package let kind: Kind
            package let file: Swift.String
            package let frozen: Swift.Bool
            package let parameters: [Swift.String]?
            package let inhabited: Swift.Bool
            package let condition: Swift.String?
            package var declared: Swift.Set<Swift.String>
            package var sendableWritten: Swift.Bool

            package init(
                name: Swift.String,
                kind: Kind,
                file: Swift.String,
                frozen: Swift.Bool = false,
                parameters: [Swift.String]? = [],
                inhabited: Swift.Bool = true,
                condition: Swift.String? = nil,
                declared: Swift.Set<Swift.String> = [],
                sendableWritten: Swift.Bool = false
            ) {
                self.name = name
                self.kind = kind
                self.file = file
                self.frozen = frozen
                self.parameters = parameters
                self.inhabited = inhabited
                self.condition = condition
                self.declared = declared
                self.sendableWritten = sendableWritten
            }
        }
    }

    extension Rule.Conformance.Subject {
        package var key: Swift.String { Rule.Conformance.key(name) }

        package var simple: Swift.String {
            Swift.String(key.split(separator: ".").last ?? "")
        }

        package func declares(_ conformance: Rule.Conformance.Name) -> Swift.Bool {
            !declared.isDisjoint(with: conformance.declaring)
        }
    }

    extension Rule.Conformance {
        package static func key(_ written: Swift.String) -> Swift.String {
            var text = written.filter { $0 != "`" && !$0.isWhitespace }
            while let range = text.firstRange(of: "::") {
                let start = text[..<range.lowerBound].lastIndex { !($0.isLetter || $0.isNumber || $0 == "_") }
                let from = start.map { text.index(after: $0) } ?? text.startIndex
                text.removeSubrange(from..<range.upperBound)
            }
            while text.hasPrefix("Swift.") { text.removeFirst(6) }
            return text
        }
    }

    extension Rule.Conformance.Subject {
    }
#endif
