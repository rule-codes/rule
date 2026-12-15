public import Rule

extension Rule.Repository.Policy.Index {
    public struct Finding: Sendable, Equatable {
        public let code: Swift.String
        public let message: Swift.String
        public let refuses: Swift.Bool

        public init(code: Swift.String, message: Swift.String, refuses: Swift.Bool) {
            self.code = code
            self.message = message
            self.refuses = refuses
        }
    }
}
