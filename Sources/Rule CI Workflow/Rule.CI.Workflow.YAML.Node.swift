#if Command
    package import Rule

    extension Rule.CI.Workflow.YAML {
        package indirect enum Node: Sendable, Equatable {
            case null
            case boolean(Bool)
            case integer(Int)
            case number(Double)
            case text(String)
            case sequence([Rule.CI.Workflow.YAML.Node])
            case mapping(Rule.CI.Workflow.YAML.Mapping)
        }
    }

    extension Rule.CI.Workflow.YAML.Node {
        package var text: String? {
            guard case .text(let value) = self else { return nil }
            return value
        }

        package var boolean: Bool? {
            guard case .boolean(let value) = self else { return nil }
            return value
        }

        package var integer: Int? {
            guard case .integer(let value) = self else { return nil }
            return value
        }

        package var mapping: Rule.CI.Workflow.YAML.Mapping? {
            guard case .mapping(let value) = self else { return nil }
            return value
        }

        package var sequence: [Self]? {
            guard case .sequence(let value) = self else { return nil }
            return value
        }

        package subscript(key: String) -> Self? {
            mapping?[key]
        }
    }

    extension Rule.CI.Workflow.YAML.Node {
        internal var pythonString: String {
            switch self {
            case .text(let value): value
            default: pythonRepr
            }
        }

        internal var pythonRepr: String {
            switch self {
            case .null: "None"
            case .boolean(let value): value ? "True" : "False"
            case .integer(let value): "\(value)"
            case .number(let value): "\(value)"
            case .text(let value): Self.repr(value)

            case .sequence(let elements):
                "[" + elements.map(\.pythonRepr).joined(separator: ", ") + "]"

            case .mapping(let mapping):
                "{"
                    + mapping.entries
                    .map { "\($0.key.pythonRepr): \($0.value.pythonRepr)" }
                    .joined(separator: ", ") + "}"
            }
        }

        package static func repr(_ value: String) -> String {
            let quote: Character =
                value.contains("'") && !value.contains("\"") ? "\"" : "'"
            var result = String(quote)
            for scalar in value.unicodeScalars {
                switch scalar {
                case "\\": result += #"\\"#
                case "\n": result += #"\n"#
                case "\r": result += #"\r"#
                case "\t": result += #"\t"#

                case let scalar where String(scalar) == String(quote):
                    result += "\\\(quote)"

                case let scalar where scalar.value < 0x20 || scalar.value == 0x7F:
                    result += "\\x" + Self.hexadecimal(scalar.value)

                default: result.unicodeScalars.append(scalar)
                }
            }
            result.append(quote)
            return result
        }

        private static func hexadecimal(_ value: UInt32) -> String {
            let digits = "0123456789abcdef"
            let high = digits[digits.index(digits.startIndex, offsetBy: Int(value >> 4))]
            let low = digits[digits.index(digits.startIndex, offsetBy: Int(value & 0xF))]
            return "\(high)\(low)"
        }
    }
#endif
