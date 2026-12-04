public import Command
public import Rule_CI_Model
public import Rule_Model

extension Rule.CI {
    /// `institute ci` — the typed continuous-integration passthrough. The
    /// family owns its own argument grammar (`execute(_:)`); the router
    /// forwards the bare tokens.
    public struct Command: Sendable, Command::Command.`Protocol` {
        public var arguments: [Swift.String]

        public init(arguments: [Swift.String] = []) { self.arguments = arguments }

        public static var configuration: Command::Command.Configuration {
            .init(
                name: "ci",
                abstract: "Operate the reabsorbed Rule.CI domain.",
                discussion: Source.usage
            )
        }

        public static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Positional<Self, Swift.String>.Many(
                    \.arguments,
                    name: "arguments",
                    placeholder: "ci-arguments",
                    arity: .atLeast(0),
                    help: .init(abstract: "Arguments forwarded to the CI family grammar.")
                )
            }
        }

        public mutating func run() async throws(Rule.Error) {
            await Rule.CI.Command.execute(arguments)
        }
    }
}
