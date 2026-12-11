extension Rule.Source.Files {
    public struct Digest: Hashable, Sendable {
        public let hex: Swift.String

        public init(_ hex: Swift.String) { self.hex = hex }
    }
}

extension Rule.Source.Files.Digest: JSON.Coded {

    public static var coder: Coder { Coder() }
}
