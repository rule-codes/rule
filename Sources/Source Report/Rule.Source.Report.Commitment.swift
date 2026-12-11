internal import JSON_Macros

extension Rule.Source.Report {
    @Coded
    public struct Commitment: Equatable, Sendable {
        public let subjects: [Rule::Rule.Source.Subject]
        public let engines: [Engine]
        public let rules: [Check]
        public let requirements: [Requirement]
        public let predicates: [Predicate]
        public let predicateRequirements: [Predicate.Requirement]

        public init(
            subjects: [Rule::Rule.Source.Subject],
            engines: [Engine],
            rules: [Check],
            requirements: [Requirement],
            predicates: [Predicate],
            predicateRequirements: [Predicate.Requirement]
        ) {
            self.subjects = subjects.sorted { $0.identity < $1.identity }
            self.engines = engines.sorted { $0.id.token < $1.id.token }
            self.rules = rules.sorted {
                ($0.id.engine.token, $0.id.token) < ($1.id.engine.token, $1.id.token)
            }
            self.requirements = requirements.sorted {
                ($0.subject, $0.engine.token) < ($1.subject, $1.engine.token)
            }
            self.predicates = predicates.sorted {
                ($0.id.engine.token, $0.id.token) < ($1.id.engine.token, $1.id.token)
            }
            self.predicateRequirements = predicateRequirements.sorted {
                ($0.subject, $0.artifacts.joined(separator: "\u{0}"))
                    < ($1.subject, $1.artifacts.joined(separator: "\u{0}"))
            }
        }
    }
}
