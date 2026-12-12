public import Rule

extension Rule.Counted {
    public struct Shape: Sendable, Hashable {
        public let parameters: [Swift.String]
        public let requirements: [Requirement]

        public init(parameters: [Swift.String], requirements: [Requirement]) {
            self.parameters = parameters
            self.requirements = requirements
        }
    }
}
