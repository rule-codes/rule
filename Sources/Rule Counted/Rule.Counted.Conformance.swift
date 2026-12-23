#if Command
    package import Rule

    extension Rule.Counted {
        package struct Conformance: Sendable, Hashable {
            package let type: Swift.String
            package let protocols: [Swift.String]
            package let requirements: [Requirement]
            package let scope: Swift.String?

            package init(type: Swift.String, protocols: [Swift.String], requirements: [Requirement] = [], scope: Swift.String? = nil) {
                self.type = type
                self.protocols = protocols
                self.requirements = requirements
                self.scope = scope
            }
        }
    }
#endif
