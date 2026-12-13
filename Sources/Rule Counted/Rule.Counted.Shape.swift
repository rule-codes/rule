package import Rule

extension Rule.Counted {
    package struct Shape: Sendable, Hashable {
        package let parameters: [Swift.String]
        package let requirements: [Requirement]

        package init(parameters: [Swift.String], requirements: [Requirement]) {
            self.parameters = parameters
            self.requirements = requirements
        }
    }
}
