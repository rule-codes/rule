#if Command
    package import Git
    internal import Git_JSON
    internal import JSON_Macros

    extension Rule.Source.Report.Commitment {
        @Coded
        package struct Requirement: Equatable, Sendable {
            package let subject: Swift.String
            package let engine: Rule::Rule.Source.Engine.ID
            package let artifacts: [Git.Path]
            package let rules: [Rule::Rule.Source.Check.ID]

            package init(
                subject: Swift.String,
                engine: Rule::Rule.Source.Engine.ID,
                artifacts: [Git.Path],
                rules: [Rule::Rule.Source.Check.ID]
            ) {
                self.subject = subject
                self.engine = engine
                self.artifacts = artifacts.sorted()
                self.rules = rules.sorted { ($0.engine.token, $0.token) < ($1.engine.token, $1.token) }
            }
        }
    }
#endif
