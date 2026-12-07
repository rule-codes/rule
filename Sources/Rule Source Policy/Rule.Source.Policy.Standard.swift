public import Rule_Model

extension Rule.Source.Policy {
    /// A package target whose public terminology is imposed by an external
    /// specification authority rather than invented by the package.
    public struct Standard: Hashable, Sendable {
        public let identity: Swift.String

        public init(_ identity: Swift.String) {
            self.identity = identity
        }
    }
}

extension Rule.Source.Policy.Standard {

    public var sourceRoot: Swift.String {
        "Sources/\(identity)/"
    }
}
