extension Rule.Source.Artifact {
    public struct Digest: Hashable, Sendable {
        public let hex: Swift.String

        public init(_ hex: Swift.String) {
            self.hex = hex
        }
    }
}

extension Rule.Source.Artifact.Digest: JSON.Coded {

    public static var coder: Coder { Coder() }
}
