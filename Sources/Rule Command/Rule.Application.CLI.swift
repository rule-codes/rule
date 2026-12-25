#if Command
    package import Command
    package import Rule

    extension Rule.Application {
        package enum CLI: Sendable, Command::Command.`Protocol` {
            case lint(Rule::Rule.Application.Lint)
            case ci(Rule::Rule.CI.Command)
            case shader(Rule::Rule.Application.Shader)
            case compose(Rule::Rule.Application.Compose)
            case workspace(Rule::Rule.Application.Workspace)
            case rename(Rule::Rule.Application.Rename)
            case retire(Rule::Rule.Application.Retire)
            case allocations(Rule::Rule.Application.Allocations)
            case coverage(Rule::Rule.Application.Coverage)
            case conformances(Rule::Rule.Application.Conformances)
            case laws(Rule::Rule.Application.Laws)
            case unused(Rule::Rule.Application.Unused)
            case waivers(Rule::Rule.Application.Waivers)
            case growth(Rule::Rule.Application.Growth)
            case hops(Rule::Rule.Application.Hops)
            case hidden(Rule::Rule.Application.Hidden)
            case secrets(Rule::Rule.Application.Secrets)
            case sweep(Rule::Rule.Application.Sweep)
            case fork(Rule::Rule.Application.Fork)
            case words(Rule::Rule.Application.Words)
            case readme(Rule::Rule.Application.Readme)
            case tag(Rule::Rule.Application.Tag)
            case traits(Rule::Rule.Application.Traits)
            case libraries(Rule::Rule.Application.Libraries)
            case context(Rule::Rule.Application.Context)
            case answers(Rule::Rule.Application.Answers)
            case test(Rule::Rule.Application.Test)
            case errors(Rule::Rule.Application.Errors)
            case `break`(Rule::Rule.Application.Break)
            case traps(Rule::Rule.Application.Traps)
        }
    }

    extension Rule.Application.CLI {

        package static var configuration: Command::Command.Configuration {
            .init(
                name: "codes",
                abstract: "Compose, lint and check the packages of rule.codes."
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Subcommand.Group {
                    Command::Command.Subcommand.Case(
                        "lint",
                        help: .init(abstract: "Lint the package in the current directory as Quality · source does."),
                        initial: { .init() },
                        map: Self.lint
                    )
                    Command::Command.Subcommand.Case(
                        "ci",
                        help: .init(abstract: "Check a package: package validate, the .gitignore generator, source."),
                        initial: { .init() },
                        map: Self.ci
                    )
                    Command::Command.Subcommand.Case(
                        "shader",
                        help: .init(abstract: "Write the package's kernels in a GPU's language."),
                        initial: { .init() },
                        map: Self.shader
                    )
                    Command::Command.Subcommand.Case(
                        "compose",
                        help: .init(abstract: "Write one package that builds and tests a list of repositories."),
                        initial: { .init() },
                        map: Self.compose
                    )
                    Command::Command.Subcommand.Case(
                        "workspace",
                        help: .init(abstract: "Write an Xcode workspace's members and its one scheme from the checkouts beside it."),
                        initial: { .init() },
                        map: Self.workspace
                    )
                    Command::Command.Subcommand.Case(
                        "rename",
                        help: .init(abstract: "Apply a lower package's renames to the checkouts that use it."),
                        initial: { .init() },
                        map: Self.rename
                    )
                    Command::Command.Subcommand.Case(
                        "retire",
                        help: .init(abstract: "Delete the forwarders that no build of the users warns at."),
                        initial: { .init() },
                        map: Self.retire
                    )
                    Command::Command.Subcommand.Case(
                        "allocations",
                        help: .init(abstract: "Say which Swift functions of a release build can reach a heap allocation."),
                        initial: { .init() },
                        map: Self.allocations
                    )
                    Command::Command.Subcommand.Case(
                        "coverage",
                        help: .init(abstract: "Say which functions of the package's library targets its tests executed."),
                        initial: { .init() },
                        map: Self.coverage
                    )
                    Command::Command.Subcommand.Case(
                        "conformances",
                        help: .init(abstract: "Say which of Sendable, Equatable and Hashable hold for the package's public value types."),
                        initial: { .init() },
                        map: Self.conformances
                    )
                    Command::Command.Subcommand.Case(
                        "laws",
                        help: .init(abstract: "Say which public protocols of the package have no law function, and which law functions its tests never run."),
                        initial: { .init() },
                        map: Self.laws
                    )
                    Command::Command.Subcommand.Case(
                        "unused",
                        help: .init(abstract: "List the public names of the package's library targets that no other repository of the fleet uses."),
                        initial: { .init() },
                        map: Self.unused
                    )
                    Command::Command.Subcommand.Case(
                        "waivers",
                        help: .init(abstract: "List each place where the package's own code opts out of the check for data races."),
                        initial: { .init() },
                        map: Self.waivers
                    )
                    Command::Command.Subcommand.Case(
                        "growth",
                        help: .init(abstract: "Count the source lines of each target, and say which commits made one grow and which issues they name."),
                        initial: { .init() },
                        map: Self.growth
                    )
                    Command::Command.Subcommand.Case(
                        "hops",
                        help: .init(abstract: "Say which Swift functions of a release build can change executor or start a task."),
                        initial: { .init() },
                        map: Self.hops
                    )
                    Command::Command.Subcommand.Case(
                        "hidden",
                        help: .init(abstract: "Say which Swift functions of a release build read state they are not given."),
                        initial: { .init() },
                        map: Self.hidden
                    )
                    Command::Command.Subcommand.Case(
                        "secrets",
                        help: .init(abstract: "Say where a release build takes a step that depends on a secret."),
                        initial: { .init() },
                        map: Self.secrets
                    )
                    Command::Command.Subcommand.Case(
                        "sweep",
                        help: .init(abstract: "The steps of the fleet sweep around compose and the lint."),
                        initial: { .fetch(.init()) },
                        map: Self.sweep
                    )
                    Command::Command.Subcommand.Case(
                        "fork",
                        help: .init(abstract: "Check a fork against the library from outside whose API it gives."),
                        initial: { .oracle(.init()) },
                        map: Self.fork
                    )
                    Command::Command.Subcommand.Case(
                        "words",
                        help: .init(abstract: "Print the fleet's fixed words and the names each one replaces."),
                        initial: { .init() },
                        map: Self.words
                    )
                    Command::Command.Subcommand.Case(
                        "readme",
                        help: .init(abstract: "Print the package's generated README, or check README.md against it."),
                        initial: { .init() },
                        map: Self.readme
                    )
                    Command::Command.Subcommand.Case(
                        "tag",
                        help: .init(abstract: "Pin the heads of a set of repositories, check them together once, and tag the closed rows that are ready."),
                        initial: { .init() },
                        map: Self.tag
                    )
                    Command::Command.Subcommand.Case(
                        "traits",
                        help: .init(abstract: "Write the derived trait set into the manifest in the current directory."),
                        initial: { .init() },
                        map: Self.traits
                    )
                    Command::Command.Subcommand.Case(
                        "libraries",
                        help: .init(abstract: "Install the apt packages that the manifests' system libraries need on a Linux runner."),
                        initial: { .init() },
                        map: Self.libraries
                    )
                    Command::Command.Subcommand.Case(
                        "context",
                        help: .init(abstract: "Print what to know before the work in the current checkout: the judgement texts that fit it and the lint rules it must obey."),
                        initial: { .init() },
                        map: Self.context
                    )
                    Command::Command.Subcommand.Case(
                        "answers",
                        help: .init(abstract: "Say whether each answer of rule.codes and the lint are there, and how old each is."),
                        initial: { .init() },
                        map: Self.answers
                    )
                    Command::Command.Subcommand.Case(
                        "test",
                        help: .init(abstract: "Build and test the package in the current directory as each repository's CI does."),
                        initial: { .init() },
                        map: Self.test
                    )
                    Command::Command.Subcommand.Case(
                        "errors",
                        help: .init(abstract: "Name every compile error of the package in one run, its tests included."),
                        initial: { .init() },
                        map: Self.errors
                    )
                    Command::Command.Subcommand.Case(
                        "break",
                        help: .init(abstract: "Say which code no test runs, and which small breaks of the code no test notices."),
                        initial: { .init() },
                        map: Self.`break`
                    )
                    Command::Command.Subcommand.Case(
                        "traps",
                        help: .init(abstract: "List each place where the package's own code can trap."),
                        initial: { .init() },
                        map: Self.traps
                    )
                }
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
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

            case .workspace(var command):
                try await command.run()
                self = .workspace(command)

            case .rename(var command):
                try await command.run()
                self = .rename(command)

            case .retire(var command):
                try await command.run()
                self = .retire(command)

            case .allocations(var command):
                try await command.run()
                self = .allocations(command)

            case .coverage(var command):
                try await command.run()
                self = .coverage(command)

            case .conformances(var command):
                try await command.run()
                self = .conformances(command)

            case .laws(var command):
                try await command.run()
                self = .laws(command)

            case .unused(var command):
                try await command.run()
                self = .unused(command)

            case .waivers(var command):
                try await command.run()
                self = .waivers(command)

            case .growth(var command):
                try await command.run()
                self = .growth(command)

            case .hops(var command):
                try await command.run()
                self = .hops(command)

            case .hidden(var command):
                try await command.run()
                self = .hidden(command)

            case .secrets(var command):
                try await command.run()
                self = .secrets(command)

            case .sweep(var command):
                try await command.run()
                self = .sweep(command)

            case .fork(var command):
                try await command.run()
                self = .fork(command)

            case .words(var command):
                try await command.run()
                self = .words(command)

            case .readme(var command):
                try await command.run()
                self = .readme(command)

            case .tag(var command):
                try await command.run()
                self = .tag(command)

            case .traits(var command):
                try await command.run()
                self = .traits(command)

            case .libraries(var command):
                try await command.run()
                self = .libraries(command)

            case .context(var command):
                try await command.run()
                self = .context(command)

            case .answers(var command):
                try await command.run()
                self = .answers(command)

            case .test(var command):
                try await command.run()
                self = .test(command)

            case .errors(var command):
                try await command.run()
                self = .errors(command)

            case .`break`(var command):
                try await command.run()
                self = .`break`(command)

            case .traps(var command):
                try await command.run()
                self = .traps(command)
            }
        }
    }
#endif
