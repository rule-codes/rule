extension Rule.Source.Engine {
    public struct Driver: Sendable {
        public let id: ID
        public let measure: @Sendable (Rule_Model::Rule.Source.Subject, Rule_Model::Rule.Source.Profile.Engine) async -> Rule_Model::Rule.Source.Measurement
        public let repair: @Sendable (Rule_Model::Rule.Source.Subject, Rule_Model::Rule.Source.Profile.Engine) async -> Rule_Model::Rule.Source.Repair.Proposal

        public init(
            id: ID,
            measure:
                @escaping @Sendable (
                    Rule_Model::Rule.Source.Subject,
                    Rule_Model::Rule.Source.Profile.Engine
                ) async -> Rule_Model::Rule.Source.Measurement,
            repair:
                @escaping @Sendable (
                    Rule_Model::Rule.Source.Subject,
                    Rule_Model::Rule.Source.Profile.Engine
                ) async -> Rule_Model::Rule.Source.Repair.Proposal
        ) {
            self.id = id
            self.measure = measure
            self.repair = repair
        }
    }
}
