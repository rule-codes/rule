internal import JSON_Macros

extension Rule.Source.Profile {
    @Coded
    public struct Receipt: Equatable, Sendable {
        public let profile: Digest
        public let tools: [Engine]

        public init(profile: Digest, tools: [Engine]) {
            self.profile = profile
            self.tools = tools.sorted { $0.id.token < $1.id.token }
        }
    }
}
