#if Command
    internal import Rule

    extension Rule.Composition.Case {
        package struct Test: Swift.Sendable, Swift.Equatable {
            package var name: Swift.String
            package var isAsync: Swift.Bool
            package var conditions: [Swift.String]

            package init(name: Swift.String, isAsync: Swift.Bool = false, conditions: [Swift.String] = []) {
                self.name = name
                self.isAsync = isAsync
                self.conditions = conditions
            }
        }
    }
#endif
