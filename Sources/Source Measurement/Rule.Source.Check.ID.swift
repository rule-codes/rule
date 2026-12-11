internal import JSON_Macros

extension Rule.Source.Check {
    @Coded
    public struct ID: Hashable, Sendable {
        public let engine: Rule::Rule.Source.Engine.ID
        public let token: Swift.String

        public init(engine: Rule::Rule.Source.Engine.ID, token: Swift.String) {
            self.engine = engine
            self.token = token
        }
    }
}
