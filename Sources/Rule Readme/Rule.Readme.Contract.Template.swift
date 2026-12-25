#if Command
    internal import Rule

    extension Rule.Readme.Contract {
        package struct Template: Sendable, Hashable {
            package let text: Swift.String

            package init(_ text: Swift.String) {
                self.text = text
            }
        }
    }

    extension Rule.Readme.Contract.Template: Swift.ExpressibleByStringLiteral {
        package init(stringLiteral value: Swift.String) {
            self.init(value)
        }
    }
#endif
