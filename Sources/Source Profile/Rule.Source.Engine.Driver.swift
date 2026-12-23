#if Command
    extension Rule.Source.Engine {
        package struct Driver: Sendable {
            package let id: ID
            package let measure: @Sendable (Rule::Rule.Source.Subject, Rule::Rule.Source.Profile.Engine) async -> Rule::Rule.Source.Measurement
            package let repair: @Sendable (Rule::Rule.Source.Subject, Rule::Rule.Source.Profile.Engine) async -> Rule::Rule.Source.Repair.Proposal

            package init(
                id: ID,
                measure:
                    @escaping @Sendable (
                        Rule::Rule.Source.Subject,
                        Rule::Rule.Source.Profile.Engine
                    ) async -> Rule::Rule.Source.Measurement,
                repair:
                    @escaping @Sendable (
                        Rule::Rule.Source.Subject,
                        Rule::Rule.Source.Profile.Engine
                    ) async -> Rule::Rule.Source.Repair.Proposal
            ) {
                self.id = id
                self.measure = measure
                self.repair = repair
            }
        }
    }
#endif
