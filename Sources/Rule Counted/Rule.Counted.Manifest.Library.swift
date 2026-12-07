public import Rule_Model

extension Rule.Counted.Manifest {
    /// A library target: the product that ships it, its name, and the directory of its sources.
    public struct Library: Sendable, Hashable {
        public let product: Swift.String
        public let target: Swift.String
        // swift-linter:disable:next raw concept
        // REASON: a path inside the package's repository, as Package.swift writes it, with / on every platform.
        public let path: Swift.String
    }
}
