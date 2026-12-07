public import Rule_Model

extension Rule.Counted {
    /// A generic type the package declares: its own generic parameters, in order, and what its declaration requires
    /// of them.
    public struct Shape: Sendable, Hashable {
        public let parameters: [Swift.String]
        public let requirements: [Requirement]

        public init(parameters: [Swift.String], requirements: [Requirement]) {
            self.parameters = parameters
            self.requirements = requirements
        }
    }
}
