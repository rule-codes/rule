package import Command
package import Rule

extension Rule.Application {
    package enum Program: Sendable, Command::Command.`Protocol` {
        case codes(Rule::Rule.Application.CLI)
    }
}

extension Rule.Application.Program {
    package static var configuration: Command::Command.Configuration {
        .init(name: "rule", abstract: "Operate rule.codes and its code fleet.")
    }

    package static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Subcommand.Group {
                Command::Command.Subcommand.Case(
                    "codes",
                    help: .init(abstract: "Operate the code fleet: compose, lint and ci."),
                    initial: { .lint(.init()) },
                    map: Self.codes
                )
            }
        }
    }

    package mutating func run() async throws(Rule::Rule.Error) {
        switch self {
        case .codes(var command):
            try await command.run()
            self = .codes(command)
        }
    }
}
