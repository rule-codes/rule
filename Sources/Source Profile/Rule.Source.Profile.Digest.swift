extension Rule.Source.Profile {
    public struct Digest: Hashable, Sendable {
        public let hex: Swift.String

        public init(_ hex: Swift.String) {
            self.hex = hex
        }
    }
}

extension Rule.Source.Profile.Digest: JSON.Coded {

    public static var coder: Coder { Coder() }
}
