public import Rule

extension Rule.Source.Policy {
    public struct Standard: Hashable, Sendable {
        public let identity: Swift.String

        public init(_ identity: Swift.String) {
            self.identity = identity
        }
    }
}

extension Rule.Source.Policy.Standard {

    internal var sourceRoot: Swift.String {
        "Sources/\(identity)/"
    }
}
