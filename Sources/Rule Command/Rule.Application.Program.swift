#if Command
    package import Command
    internal import Version
    package import Rule

    extension Rule.Application {
        package enum Program: Sendable, Command::Command.`Protocol` {
            case codes(Rule::Rule.Application.CLI)
            case version(Rule::Rule.Application.Version)
        }
    }

    extension Rule.Application.Program {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "rule",
                abstract: "Operate rule.codes and its code fleet.",
                version: Rule.Application.Version.built.isEmpty ? nil : Version::Version.Opaque(Rule.Application.Version.built)
            )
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
                    Command::Command.Subcommand.Case(
                        "version",
                        help: .init(abstract: "Say which commit this rule was built from, and whether it is main's head."),
                        initial: { .init() },
                        map: Self.version
                    )
                }
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            switch self {
            case .codes(var command):
                try await command.run()
                self = .codes(command)

            case .version(var command):
                try await command.run()
                self = .version(command)
            }
        }
    }
#endif
