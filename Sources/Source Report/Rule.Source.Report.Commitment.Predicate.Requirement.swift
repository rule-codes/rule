internal import JSON_Macros

extension Rule.Source.Report.Commitment.Predicate {
    @Coded
    public struct Requirement: Equatable, Sendable {
        public let subject: Swift.String
        public let artifacts: [Swift.String]
        public let predicates: [Rule::Rule.Source.Check.ID]

        public init(
            subject: Swift.String,
            artifacts: [Swift.String],
            predicates: [Rule::Rule.Source.Check.ID]
        ) {
            self.subject = subject
            self.artifacts = artifacts.sorted()
            self.predicates = predicates.sorted {
                ($0.engine.token, $0.token) < ($1.engine.token, $1.token)
            }
        }
    }
}
