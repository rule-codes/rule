#if Command
    package import JSON

    extension Rule.Source.Profile {
        package struct Engine: Equatable, Sendable {
            package let id: Rule::Rule.Source.Engine.ID
            package let executable: Swift.String
            package let tool: Digest
            package let configuration: Configuration
            package let environment: [Swift.String: Swift.String]
            package let artifactKinds: [Rule::Rule.Source.Artifact.Kind]
            package let rules: [Rule::Rule.Source.Check.ID]

            package init(
                id: Rule::Rule.Source.Engine.ID,
                executable: Swift.String,
                tool: Digest,
                environment: [Swift.String: Swift.String] = [:],
                artifactKinds: [Rule::Rule.Source.Artifact.Kind],
                rules: [Rule::Rule.Source.Check.ID],
                configuration: Configuration
            ) {
                self.id = id
                self.executable = executable
                self.tool = tool
                self.configuration = configuration
                self.environment = environment
                self.artifactKinds = artifactKinds.sorted()
                self.rules = rules.sorted {
                    ($0.engine.token, $0.token) < ($1.engine.token, $1.token)
                }
            }
        }
    }

    extension Rule.Source.Profile.Engine: JSON.Coded {
        package static var coder: Coder { Coder() }
    }
#endif
