internal import JSON_Macros

extension Rule.Source.Check {
    @Coded
    package struct ID: Hashable, Sendable {
        package let engine: Rule::Rule.Source.Engine.ID
        package let token: Swift.String

        package init(engine: Rule::Rule.Source.Engine.ID, token: Swift.String) {
            self.engine = engine
            self.token = token
        }
    }
}
