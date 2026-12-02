public import Command
public import Command_Schema
public import Institute_CI_Model
public import Institute_Model

extension Institute.Application {
    /// `rule codes`: one typed subcommand per family verb, and nothing else. Every option, every validation, and every
    /// execution body lives with its family; this type only names the
    /// grammar's first token.
    public enum CLI: Sendable, Command_Schema::Command.`Protocol` {
        case lint(Institute.Application.Lint)
        case ci(Institute.CI.Command)
        case shader(Institute.Application.Shader)
        case compose(Institute.Application.Compose)

        public static var configuration: Command_Schema::Command.Configuration {
            .init(
                name: "codes",
                abstract: "Compose, lint and check the packages of rule.codes."
            )
        }

        public static var schema: Command_Schema::Command.Schema.Definition<Self> {
            .init {
                Command_Schema::Command.Subcommand.Group {
                    Command_Schema::Command.Subcommand.Case(
                        "lint",
                        help: .init(abstract: "Lint the package in the current directory as Quality · source does."),
                        initial: { .init() },
                        map: Self.lint
                    )
                    Command_Schema::Command.Subcommand.Case(
                        "ci",
                        help: .init(abstract: "Check a package: package validate, the .gitignore generator, source."),
                        initial: { .init() },
                        map: Self.ci
                    )
                    Command_Schema::Command.Subcommand.Case(
                        "shader",
                        help: .init(abstract: "Write the package's kernels in a GPU's language."),
                        initial: { .init() },
                        map: Self.shader
                    )
                    Command_Schema::Command.Subcommand.Case(
                        "compose",
                        help: .init(abstract: "Write one package that builds and tests a list of repositories."),
                        initial: { .init() },
                        map: Self.compose
                    )
                }
            }
        }

        public mutating func run() async throws(Institute.Error) {
            switch self {
            case .lint(var command):
                try await command.run()
                self = .lint(command)
            case .ci(var command):
                try await command.run()
                self = .ci(command)
            case .shader(var command):
                try await command.run()
                self = .shader(command)
            case .compose(var command):
                try await command.run()
                self = .compose(command)
            }
        }
    }
}
