public import Command
public import Rule_Model

extension Rule.Application {
    /// `rule codes sweep`: the steps of the fleet sweep around `rule codes compose` and the lint, one subcommand
    /// each, so that a sweep's workflow calls one command per step. Each reads and writes the sweep's work
    /// directory; `Rule.Sweep` names its files.
    public enum Sweep: Sendable, Command::Command.`Protocol` {
        case fetch(Fetch)
        case graph(Graph)
        case plan(Plan)
        case groups(Groups)
        case part(Part)
        case lint(Lint)
        case checks(Checks)
        case choose(Choose)
        case package(Package)

        public static var configuration: Command::Command.Configuration {
            .init(name: "sweep", abstract: "The steps of the fleet sweep: fetch, graph, plan, groups, part, lint, checks, choose and package.")
        }

        public static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Subcommand.Group {
                    Command::Command.Subcommand.Case(
                        "fetch",
                        help: .init(abstract: "Fetch repositories of the organization at the sweep's heads, one commit deep."),
                        initial: { .init() },
                        map: Self.fetch
                    )
                    Command::Command.Subcommand.Case(
                        "graph",
                        help: .init(abstract: "Print the graph of the fetched fleet as JSON."),
                        initial: { .init() },
                        map: Self.graph
                    )
                    Command::Command.Subcommand.Case(
                        "plan",
                        help: .init(abstract: "Print the parts of a sweep as JSON."),
                        initial: { .init() },
                        map: Self.plan
                    )
                    Command::Command.Subcommand.Case(
                        "groups",
                        help: .init(abstract: "Print the groups of a daily sweep (Windows or Embedded) as JSON."),
                        initial: { .init() },
                        map: Self.groups
                    )
                    Command::Command.Subcommand.Case(
                        "part",
                        help: .init(abstract: "Build and test one part of a sweep, with one result for each repository it tests."),
                        initial: { .init() },
                        map: Self.part
                    )
                    Command::Command.Subcommand.Case(
                        "lint",
                        help: .init(abstract: "Lint the repositories of one shard at the sweep's heads."),
                        initial: { .init() },
                        map: Self.lint
                    )
                    Command::Command.Subcommand.Case(
                        "checks",
                        help: .init(abstract: "Run the two checks, allocations and validate, of the repositories of one shard at the sweep's heads."),
                        initial: { .init() },
                        map: Self.checks
                    )
                    Command::Command.Subcommand.Case(
                        "choose",
                        help: .init(abstract: "Say whether a head moved since the last sweep, and write the shards of the lint it owes."),
                        initial: { .init() },
                        map: Self.choose
                    )
                    Command::Command.Subcommand.Case(
                        "package",
                        help: .init(abstract: "Build the packages of one group of a daily sweep, each on its own, from nothing."),
                        initial: { .init() },
                        map: Self.package
                    )
                }
            }
        }

        public mutating func run() async throws(Rule_Model::Rule.Error) {
            switch self {
            case .fetch(var command):
                try await command.run()
                self = .fetch(command)

            case .graph(var command):
                try await command.run()
                self = .graph(command)

            case .plan(var command):
                try await command.run()
                self = .plan(command)

            case .groups(var command):
                try await command.run()
                self = .groups(command)

            case .part(var command):
                try await command.run()
                self = .part(command)

            case .lint(var command):
                try await command.run()
                self = .lint(command)

            case .checks(var command):
                try await command.run()
                self = .checks(command)

            case .choose(var command):
                try await command.run()
                self = .choose(command)

            case .package(var command):
                try await command.run()
                self = .package(command)
            }
        }
    }
}
