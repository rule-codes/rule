#if Command
    package import Rule

    extension Rule.Conformance {
        package struct Probe: Sendable {
            package let text: Swift.String
            package let lines: [Swift.Int: Question]

            package init(imports: [Swift.String], questions: [Question]) {
                var text: [Swift.String] = imports.sorted().map { "import \($0)" }
                text += [
                    "",
                    "func ask<T: Swift.Sendable & ~Swift.Copyable & ~Swift.Escapable>(sendable: T.Type) {}",
                    "func ask<T: Swift.Equatable & ~Swift.Copyable & ~Swift.Escapable>(equatable: T.Type) {}",
                    "func ask<T: Swift.Hashable & ~Swift.Copyable & ~Swift.Escapable>(hashable: T.Type) {}",
                    "",
                    "final class \(Self.object): Swift.Sendable, Swift.Hashable {",
                    "    static func == (lhs: \(Self.object), rhs: \(Self.object)) -> Swift.Bool { lhs === rhs }",
                    "    func hash(into hasher: inout Swift.Hasher) {}",
                    "}",
                    "",
                    "func probe() {",
                ]
                var lines: [Swift.Int: Question] = [:]
                for question in questions {
                    let call = "    ask(\(question.conformance.label): \(question.type).self)"
                    if let condition = question.subject.condition {
                        text.append("    #if \(condition)")
                        text.append(call)
                        lines[text.count] = question
                        text.append("    #else")
                        text.append("    #warning(\"\(Self.absent)\")")
                        lines[text.count] = question
                        text.append("    #endif")
                    } else {
                        text.append(call)
                        lines[text.count] = question
                    }
                }
                text.append("}")
                self.text = text.joined(separator: "\n") + "\n"
                self.lines = lines
            }
        }
    }

    extension Rule.Conformance.Name {
        var label: Swift.String {
            switch self {
            case .sendable: "sendable"
            case .equatable: "equatable"
            case .hashable: "hashable"
            }
        }
    }

    extension Rule.Conformance.Probe {

        package static let absent = "absent on this platform"
        package static let object = "ProbeObject"
    }
#endif
