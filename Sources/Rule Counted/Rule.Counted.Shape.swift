#if Command
    package import Rule

    extension Rule.Counted {
        package struct Shape: Sendable, Hashable {
            package let parameters: [Swift.String]
            package let requirements: [Requirement]
            package let isClass: Swift.Bool
            package let isHeldNowhere: Swift.Bool
            package let isNonescapable: Swift.Bool

            package init(parameters: [Swift.String], requirements: [Requirement], isClass: Swift.Bool = false, isHeldNowhere: Swift.Bool = false, isNonescapable: Swift.Bool = false) {
                self.parameters = parameters
                self.requirements = requirements
                self.isClass = isClass
                self.isHeldNowhere = isHeldNowhere
                self.isNonescapable = isNonescapable
            }
        }
    }
#endif
