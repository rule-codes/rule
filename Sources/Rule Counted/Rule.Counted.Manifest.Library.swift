public import Rule

extension Rule.Counted.Manifest {
    public struct Library: Sendable, Hashable {
        public let product: Swift.String
        public let target: Swift.String
        // swift-linter:disable:next raw concept
        // REASON: a path inside the package's repository, as Package.swift writes it, with / on every platform.
        public let path: Swift.String
        public let settings: [Swift.String]

        // swift-linter:disable:next raw concept
        // REASON: a path inside the package's repository, as Package.swift writes it, with / on every platform.
        public init(product: Swift.String, target: Swift.String, path: Swift.String, settings: [Swift.String] = []) {
            self.product = product
            self.target = target
            self.path = path
            self.settings = settings
        }
    }
}
