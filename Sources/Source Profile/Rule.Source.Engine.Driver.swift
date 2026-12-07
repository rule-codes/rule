extension Rule.Source.Engine {
    public struct Driver: Sendable {
        public let id: ID
        public let measure: @Sendable (Rule::Rule.Source.Subject, Rule::Rule.Source.Profile.Engine) async -> Rule::Rule.Source.Measurement
        public let repair: @Sendable (Rule::Rule.Source.Subject, Rule::Rule.Source.Profile.Engine) async -> Rule::Rule.Source.Repair.Proposal

        public init(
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
