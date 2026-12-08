import Async_Fanout
public import Command
import File_System
import Git
import JSON
public import Rule
import Rule_Composition
import Rule_Sweep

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
        case harness(Harness)
    }
}

extension Rule.Application.Sweep {
    /// The JSON a file of the work directory holds.
    static func read(_ file: Swift.String) throws(Rule::Rule.Error) -> JSON {
        let text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path(file))
        do throws(JSON.Error) {
            return try JSON.parse(text)
        } catch {
            throw .configuration("\(file) is not JSON: \(error)")
        }
    }

    /// The lines of a JSON Lines file, each parsed; a file that is not there has none.
    static func lines(_ file: Swift.String) throws(Rule::Rule.Error) -> [JSON] {
        let path = try Rule.Application.Compose.path(file)
        guard File.System.Stat.exists(at: path) else { return [] }
        var lines: [JSON] = []
        for line in try Rule::Rule.Composition.text(at: path).split(separator: "\n") where !line.isEmpty {
            do throws(JSON.Error) {
                lines.append(try JSON.parse(Swift.String(line)))
            } catch {
                throw .configuration("a line of \(file) is not JSON: \(error)")
            }
        }
        return lines
    }

    /// The heads of `heads.json`, `[{"name", "sha"}]`, by name.
    static func heads(_ file: Swift.String) throws(Rule::Rule.Error) -> [Swift.String: Swift.String] {
        var heads: [Swift.String: Swift.String] = [:]
        for head in try read(file).array ?? [] { heads[Swift.String(head["name"])] = Swift.String(head["sha"]) }
        return heads
    }

    /// The nodes of `graph.json`.
    static func graph(_ file: Swift.String) throws(Rule::Rule.Error) -> [Rule::Rule.Composition.Plan.Node] {
        (try read(file).array ?? []).map(Rule::Rule.Composition.Plan.Node.init(json:))
    }

    /// A checkout of `<organization>/<name>` at `sha`, one commit deep, in `<directory>/<name>`, with a branch
    /// `main` at that commit; four attempts, 5, 10 and 15 seconds apart on `clock`. A checkout already there is
    /// kept. A failed last attempt leaves nothing, which a caller would take for a checkout.
    static func fetch(
        _ name: Swift.String,
        at sha: Swift.String,
        into directory: Swift.String,
        clock: some Swift.Clock<Swift.Duration> = Swift.ContinuousClock()
    ) async throws(Rule::Rule.Error) {
        let root = "\(directory)/\(name)"
        guard !File(try Rule.Application.Compose.path("\(root)/.git")).stat.isDirectory else { return }
        guard let object = Git.Object.ID(rawValue: sha) else { throw .repository("\(sha) is not the commit of \(name)") }
        let path = try Rule.Application.Compose.path(root)
        var last = ""
        for attempt in 1...4 {
            do throws(Rule::Rule.Error) {
                try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                    remove(root)
                    try Rule.Application.Compose.make(root)
                    do throws(Git.Client.Error) {
                        let client = Git.Client()
                        try client.initialize(at: path, worktree: .created)
                        try client.fetch(
                            "https://github.com/\(Rule.organization)/\(name)",
                            object: object,
                            into: try Self.reference("refs/remotes/origin/main"),
                            depth: .one,
                            at: path
                        )
                        try client.checkout(detached: object, at: path)
                        try client.branch("main", at: object, in: path)
                        // rule reads a checkout's repository from origin's URL.
                        try client.remote("origin", url: "https://github.com/\(Rule.organization)/\(name)", at: path)
                    } catch {
                        throw .repository("\(error)")
                    }
                }
                return
            } catch {
                last = "\(error)"
            }
            if attempt < 4 {
                do { try await clock.sleep(for: .seconds(attempt * 5)) } catch {}
            }
        }
        remove(root)
        throw .repository("cannot fetch \(Rule.organization)/\(name) at \(sha): \(last)")
    }

    /// A ref name the sweep writes, which is always valid.
    static func reference(_ name: Swift.String) throws(Git.Client.Error) -> Git.Ref.Name {
        do throws(Git.Ref.Name.Error) {
            return try Git.Ref.Name(name)
        } catch {
            throw .object(name)
        }
    }

    /// Removes a file or directory with what it holds, when it is there.
    static func remove(_ text: Swift.String) {
        let path: File.Path
        do { path = try Rule.Application.Compose.path(text) } catch { return }
        guard File.System.Stat.exists(at: path) else { return }
        do { try File.System.Delete.delete(at: path, contents: .deleted) } catch {}
    }
}

extension Rule.Application.Sweep {
    /// Fetches each of `names` at its head, 16 at a time, into `directory`; the names that could not be fetched,
    /// each with its error.
    static func fetch(
        _ names: [Swift.String],
        heads: [Swift.String: Swift.String],
        into directory: Swift.String
    ) async -> [(name: Swift.String, error: Swift.String)] {
        let outcomes: [Swift.String?] = await Async.Fanout(jobs: 16).map(names) { name in
            guard let sha = heads[name] else { return "the heads do not name it" }
            do throws(Rule::Rule.Error) {
                try await fetch(name, at: sha, into: directory)
                return nil
            } catch {
                return "\(error)"
            }
        }
        return zip(names, outcomes).compactMap { name, error in error.map { (name, $0) } }
    }
}

extension Rule.Application.Sweep {

    public static var configuration: Command::Command.Configuration {
        .init(name: "sweep", abstract: "The steps of the fleet sweep: fetch, graph, plan, groups, part, lint, checks, choose, package and harness.")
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
                Command::Command.Subcommand.Case(
                    "harness",
                    help: .init(abstract: "Change the repositories one part of a sweep tests with a tool, and keep each change only when it is proven."),
                    initial: { .init() },
                    map: Self.harness
                )
            }
        }
    }

    public mutating func run() async throws(Rule::Rule.Error) {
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

        case .harness(var command):
            try await command.run()
            self = .harness(command)
        }
    }
}
