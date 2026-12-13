internal import JSON_Macros

extension Rule.Source.Report.Commitment.Predicate {
    @Coded
    package struct Requirement: Equatable, Sendable {
        package let subject: Swift.String
        package let artifacts: [Swift.String]
        package let predicates: [Rule::Rule.Source.Check.ID]

        package init(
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
