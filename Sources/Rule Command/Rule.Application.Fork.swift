public import Command
public import Rule

extension Rule.Application {
    public enum Fork: Sendable, Command::Command.`Protocol` {
        case oracle(Oracle)
    }
}

extension Rule.Application.Fork {
    public static var configuration: Command::Command.Configuration {
        .init(name: "fork", abstract: "Check a fork against the library from outside whose API it gives.")
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Subcommand.Group {
                Command::Command.Subcommand.Case(
                    "oracle",
                    help: .init(abstract: "Build and run the upstream's tests against the fork, and write each gap."),
                    initial: { .init() },
                    map: Self.oracle
                )
            }
        }
    }

    public mutating func run() async throws(Rule::Rule.Error) {
        switch self {
        case .oracle(var command):
            try await command.run()
            self = .oracle(command)
        }
    }
}
