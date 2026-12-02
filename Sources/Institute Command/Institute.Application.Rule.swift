public import Command
public import Command_Schema
public import Institute_Model

extension Institute.Application {
    /// `rule`: the one program for what rule.codes and rule.law run. What is about the code fleet sits under
    /// `rule codes`: `rule codes compose`, `rule codes lint`, `rule codes ci -- package validate`.
    public enum Rule: Sendable, Command_Schema::Command.`Protocol` {
        case codes(Institute.Application.CLI)
    }
}

extension Institute.Application.Rule {
    public static var configuration: Command_Schema::Command.Configuration {
        .init(name: "rule", abstract: "Operate rule.codes and its code fleet.")
    }

    public static var schema: Command_Schema::Command.Schema.Definition<Self> {
        .init {
            Command_Schema::Command.Subcommand.Group {
                Command_Schema::Command.Subcommand.Case(
                    "codes",
                    help: .init(abstract: "Operate the code fleet: compose, lint and ci."),
                    initial: { .lint(.init()) },
                    map: Self.codes
                )
            }
        }
    }

    public mutating func run() async throws(Institute.Error) {
        switch self {
        case .codes(var command):
            try await command.run()
            self = .codes(command)
        }
    }
}
