public import Command
public import Rule

extension Rule.Application {
    /// `rule`: the one program for what rule.codes and rule.law run. What is about the code fleet sits under
    /// `rule codes`: `rule codes compose`, `rule codes lint`, `rule codes ci -- package validate`.
    public enum Program: Sendable, Command::Command.`Protocol` {
        case codes(Rule::Rule.Application.CLI)
    }
}

extension Rule.Application.Program {
    public static var configuration: Command::Command.Configuration {
        .init(name: "rule", abstract: "Operate rule.codes and its code fleet.")
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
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

    public mutating func run() async throws(Rule::Rule.Error) {
        switch self {
        case .codes(var command):
            try await command.run()
            self = .codes(command)
        }
    }
}
