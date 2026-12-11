extension Rule.Source.Engine {
    public struct ID: Hashable, Sendable {
        public let token: Swift.String

        public init(_ token: Swift.String) {
            self.token = token
        }
    }
}

extension Rule.Source.Engine.ID: JSON.Coded {

    public static var coder: Coder { Coder() }
}
