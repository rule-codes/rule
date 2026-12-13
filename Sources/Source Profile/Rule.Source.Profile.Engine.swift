internal import JSON_Macros

extension Rule.Source.Profile {
    @Coded
    package struct Engine: Equatable, Sendable {
        package let id: Rule::Rule.Source.Engine.ID
        package let executable: Swift.String
        package let tool: Digest
        package let configuration: Digest
        // swift-linter:disable:next raw concept
        // REASON: a field of the serialized source profile, written into its JSON and handed to the engine as an argument; the profile's digest covers the text as written; looked at File.Path.
        package let configurationPath: Swift.String
        package let environment: [Swift.String: Swift.String]
        package let artifactKinds: [Rule::Rule.Source.Artifact.Kind]
        package let rules: [Rule::Rule.Source.Check.ID]

        package init(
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
