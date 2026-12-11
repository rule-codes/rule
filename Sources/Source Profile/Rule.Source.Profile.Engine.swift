internal import JSON_Macros

extension Rule.Source.Profile {
    @Coded
    public struct Engine: Equatable, Sendable {
        public let id: Rule::Rule.Source.Engine.ID
        public let executable: Swift.String
        public let tool: Digest
        public let configuration: Digest
        // swift-linter:disable:next raw concept
        // REASON: a field of the serialized source profile, written into its JSON and handed to the engine as an argument; the profile's digest covers the text as written; looked at File.Path.
        public let configurationPath: Swift.String
        public let environment: [Swift.String: Swift.String]
        public let artifactKinds: [Rule::Rule.Source.Artifact.Kind]
        public let rules: [Rule::Rule.Source.Check.ID]

        public init(
            id: Rule::Rule.Source.Engine.ID,
            executable: Swift.String,
            tool: Digest,
            configuration: Digest,
            // swift-linter:disable:next raw concept
            // REASON: a field of the serialized source profile, written into its JSON and handed to the engine as an argument; the profile's digest covers the text as written; looked at File.Path.
            configurationPath: Swift.String,
            environment: [Swift.String: Swift.String] = [:],
            artifactKinds: [Rule::Rule.Source.Artifact.Kind],
            rules: [Rule::Rule.Source.Check.ID]
        ) {
            self.id = id
            self.executable = executable
            self.tool = tool
            self.configuration = configuration
            self.configurationPath = configurationPath
            self.environment = environment
            self.artifactKinds = artifactKinds.sorted()
            self.rules = rules.sorted {
                ($0.engine.token, $0.token) < ($1.engine.token, $1.token)
            }
        }
    }
}
