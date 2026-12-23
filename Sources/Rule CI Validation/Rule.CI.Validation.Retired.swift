#if Command
    package import Rule
    package import Rule_CI_Workflow

    import struct Swift.String

    extension Rule.CI.Validation {
        package enum Retired {
        }
    }

    extension Rule.CI.Validation.Retired {
        package static func quoted(_ value: String) -> String {
            let escaped =
                value
                .replacing("\\", with: "\\\\")
                .replacing("\n", with: "\\n")
                .replacing("\t", with: "\\t")
                .replacing("\r", with: "\\r")
            if escaped.contains("'") && !escaped.contains("\"") {
                return "\"\(escaped)\""
            }
            return "'\(escaped.replacing("'", with: "\\'"))'"
        }

        package static func list(_ values: [String]) -> String {
            "[\(values.map(quoted).joined(separator: ", "))]"
        }

        package static func value(_ node: Rule::Rule.CI.Workflow.YAML.Node) -> String {
            switch node {
            case .null: "None"
            case .boolean(let value): value ? "True" : "False"
            case .integer(let value): "\(value)"
            case .number(let value): "\(value)"
            case .text(let value): quoted(value)
            case .sequence(let value): "[\(value.map(self.value).joined(separator: ", "))]"
            case .mapping: "{...}"
            }
        }

        package static func isTruthy(_ node: Rule::Rule.CI.Workflow.YAML.Node) -> Bool {
            switch node {
            case .null: false
            case .boolean(let value): value
            case .integer(let value): value != 0
            case .number(let value): value != 0
            case .text(let value): !value.isEmpty
            case .sequence(let value): !value.isEmpty
            case .mapping(let value): !value.entries.isEmpty
            }
        }
    }
#endif
