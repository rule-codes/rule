public import Package_Manager
public import Rule_Model

extension Rule.Composition {
    /// The two library products the composition adds to a member's package, which the root package depends on.
    public struct Products: Swift.Sendable {
        /// Every target that is neither a test nor a macro, an executable or another special kind.
        public let sources: Package.Product.Name
        /// Every test target, as a library target, and the twins of the macros they import.
        public let tests: Package.Product.Name

        public init(member: Package.Name) {
            self.sources = .init(_unchecked: "\(member) (sources)")
            self.tests = .init(_unchecked: "\(member) (tests)")
        }
    }
}
