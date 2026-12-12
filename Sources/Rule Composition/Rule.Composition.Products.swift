public import Package_Manager
public import Rule

extension Rule.Composition {
    public struct Products: Swift.Sendable {
        public let sources: Package.Product.Name
        public let tests: Package.Product.Name

        public init(member: Package.Name) {
            self.sources = .init(_unchecked: "\(member) (sources)")
            self.tests = .init(_unchecked: "\(member) (tests)")
        }
    }
}
