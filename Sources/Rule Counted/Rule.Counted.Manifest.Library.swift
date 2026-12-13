internal import Rule

extension Rule.Counted.Manifest {
    package struct Library: Sendable, Hashable {
        package let product: Swift.String
        package let target: Swift.String
        // swift-linter:disable:next raw concept
        // REASON: a path inside the package's repository, as Package.swift writes it, with / on every platform.
        package let path: Swift.String
        package let settings: [Swift.String]

        // swift-linter:disable:next raw concept
        // REASON: a path inside the package's repository, as Package.swift writes it, with / on every platform.
        package init(product: Swift.String, target: Swift.String, path: Swift.String, settings: [Swift.String] = []) {
            self.product = product
            self.target = target
            self.path = path
            self.settings = settings
        }
    }
}
