#if Command
    package import Rule

    extension Rule.CI.Workflow.YAML {
        package enum Canonical {
        }
    }

    extension Rule.CI.Workflow.YAML.Canonical {
        package static func json(_ node: Rule.CI.Workflow.YAML.Node) -> String {
            switch node {
            case .null:
                return "null"

            case .boolean(let value):
                return value ? "true" : "false"

            case .integer(let value):
                return String(value)

            case .number(let value):
                return String(value)

            case .text(let value):
                return quoted(value)

            case .sequence(let elements):
                return "[" + elements.map(json).joined(separator: ",") + "]"

            case .mapping(let mapping):
                let members = mapping.entries
                    .map { (key(from: $0.key), json($0.value)) }
                    .sorted { $0.0 < $1.0 }
                    .map { "\(quoted($0.0)):\($0.1)" }
                return "{" + members.joined(separator: ",") + "}"
            }
        }

        private static func key(from node: Rule.CI.Workflow.YAML.Node) -> String {
            switch node {
            case .text(let value): value
            case .boolean(let value): value ? "true" : "false"
            case .integer(let value): String(value)
            case .number(let value): String(value)
            case .null: "null"
            default: json(node)
            }
        }

        private static func quoted(_ value: String) -> String {
            var result = "\""
            for scalar in value.unicodeScalars {
                switch scalar {
                case "\"": result += "\\\""
                case "\\": result += "\\\\"
                case "\n": result += "\\n"
                case "\r": result += "\\r"
                case "\t": result += "\\t"

                case let scalar where scalar.value < 0x20:
                    result += "\\u" + hexadecimal(scalar.value)

                case let scalar:
                    result.unicodeScalars.append(scalar)
                }
            }
            return result + "\""
        }

        private static func hexadecimal(_ value: UInt32) -> String {
            let digits = "0123456789abcdef"
            var result = ""
            for shift in stride(from: 12, through: 0, by: -4) {
                let nibble = Int((value >> UInt32(shift)) & 0xF)
                result.append(Array(digits)[nibble])
            }
            return result
        }
    }
#endif
