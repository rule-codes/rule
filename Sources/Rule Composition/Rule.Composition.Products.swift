package import Package_Manager
internal import Rule

extension Rule.Composition {
    package struct Products: Swift.Sendable {
        package let sources: Package.Product.Name
        package let tests: Package.Product.Name

        package init(member: Package.Name) {
            self.sources = .init(_unchecked: "\(member) (sources)")
            self.tests = .init(_unchecked: "\(member) (tests)")
        }
    }
}
