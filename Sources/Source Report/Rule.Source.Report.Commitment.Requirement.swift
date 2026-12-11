internal import JSON_Macros

extension Rule.Source.Report.Commitment {
    @Coded
    public struct Requirement: Equatable, Sendable {
        public let subject: Swift.String
        public let engine: Rule::Rule.Source.Engine.ID
        public let artifacts: [Swift.String]
        public let rules: [Rule::Rule.Source.Check.ID]

        public init(
            subject: Swift.String,
            engine: Rule::Rule.Source.Engine.ID,
            artifacts: [Swift.String],
            rules: [Rule::Rule.Source.Check.ID]
        ) {
            self.subject = subject
            self.engine = engine
            self.artifacts = artifacts.sorted()
            self.rules = rules.sorted { ($0.engine.token, $0.token) < ($1.engine.token, $1.token) }
        }
    }
}
