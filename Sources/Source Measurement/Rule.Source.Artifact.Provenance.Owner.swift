extension Rule.Source.Artifact.Provenance {
    public struct Owner: Hashable, Sendable {
        public let identity: Swift.String

        public init(_ identity: Swift.String) {
            self.identity = identity
        }
    }
}

extension Rule.Source.Artifact.Provenance.Owner: JSON.Coded {

    public static var coder: Coder { Coder() }
}
