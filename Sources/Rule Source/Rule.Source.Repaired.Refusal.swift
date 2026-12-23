#if Command
    internal import Rule

    extension Rule.Source.Repaired {
        package struct Refusal: Swift.Error, Sendable, Equatable, CustomStringConvertible {
            package let description: Swift.String

            package init(_ description: Swift.String) {
                self.description = description
            }
        }
    }
#endif
