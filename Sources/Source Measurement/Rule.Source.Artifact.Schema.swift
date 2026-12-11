extension Rule.Source.Artifact {
    public struct Schema: Hashable, Sendable {
        public let token: Swift.String

        public init(_ token: Swift.String) {
            self.token = token
        }
    }
}

extension Rule.Source.Artifact.Schema: JSON.Coded {

    public static var coder: Coder { Coder() }
}
