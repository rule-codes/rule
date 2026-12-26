#if Command
    import Async_Fanout
    package import Command
    import File_System
    import Git
    import Git_Client
    import JSON
    package import Rule
    import Rule_Composition
    import Rule_Sweep
    import Sweep

    extension Rule.Application {
        package enum Sweep: Sendable, Command::Command.`Protocol` {
            case heads(Heads)
            case fetch(Fetch)
            case graph(Graph)
            case plan(Plan)
            case groups(Groups)
            case part(Part)
            case lint(Lint)
            case checks(Checks)
            case reports(Reports)
            case choose(Choose)
            case package(Package)
            case reason(Reason)
            case harness(Harness)
            case push(Push)
            case readmes(Readmes)
            case expectations(Expectations)
            case lintID(LintID)
            case claim(Claim)
            case keep(Keep)
            case probe(Probe)
            case fixture(Fixture)
            case judge(Judge)
            case alarm(Alarm)
            case settle(Settle)
            case moved(Moved)
            case start(Start)
            case loosened(Loosened)
            case harnessRecord(Harness.Record)
            case last(Last)
            case going(Going)
            case devices(Devices)
            case macos(Macos)
            case credential(Credential)
            case skip(Skip)
            case expiry(Expiry)
            case checkout(Checkout)
            case build(Build)
            case within(Within)
            case failures(Failures)
            case database(Database)
            case server(Server)
            case reader(Reader)
            case reuse(Reuse)
            case remember(Remember)
            case list(List)
        }
    }

    extension Rule.Application.Sweep {
        static func read(_ file: Swift.String) throws(Rule::Rule.Error) -> JSON {
            let text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path(file))
            do throws(JSON.Error) {
                return try JSON.parse(text)
            } catch {
                throw .configuration("\(file) is not JSON: \(error)")
            }
        }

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

        static func heads(_ file: Swift.String) throws(Rule::Rule.Error) -> [Swift.String: Head] {
            var heads: [Swift.String: Head] = [:]
            for head in try read(file).array ?? [] {
                let owner = Swift.String(head["owner"])
                heads[Swift.String(head["name"])] = Head(sha: Swift.String(head["sha"]), owner: owner.isEmpty ? Rule.organization : owner)
            }
            return heads
        }

        static func graph(_ file: Swift.String) throws(Rule::Rule.Error) -> [Rule::Rule.Composition.Plan.Node] {
            (try read(file).array ?? []).map(Rule::Rule.Composition.Plan.Node.init(json:))
        }

        static let tries = 4

        static func unfetched(_ error: Swift.String) -> [Sweep::Sweep.Attempt] {
            guard !Rule::Rule.Sweep.Outage.refused(in: error) else {
                return [.init(kind: .failed, detail: "its checkout is \(Rule::Rule.Sweep.Outage.unreadable)")]
            }
            return Swift.Array(repeating: Sweep::Sweep.Attempt(kind: .network, detail: "its checkout could not be fetched"), count: tries)
        }

        static func text(_ error: Git.Client.Error) -> Swift.String {
            guard case .command(let arguments, _, _, let stderr) = error else { return "\(error)" }
            return "git \(arguments.joined(separator: " ")): \(Swift.String(decoding: stderr, as: Swift.UTF8.self))"
        }

        static func fetch(
            _ name: Swift.String,
            at head: Head,
            into directory: Swift.String,
            site: Swift.String = "https://github.com",
            clock: some Swift.Clock<Swift.Duration> = Swift.ContinuousClock()
        ) async throws(Rule::Rule.Error) {
            let sha = head.sha
            let address = "\(site)/\(head.owner)/\(name)"
            guard let origin = Git.Remote.Location(rawValue: address) else { throw .repository("\(address) is no remote of \(name)") }
            let root = "\(directory)/\(name)"
            guard !File(try Rule.Application.Compose.path("\(root)/.git")).stat.isDirectory else { return }
            guard let object = Git.Object.ID(rawValue: sha) else { throw .repository("\(sha) is not the commit of \(name)") }
            let path = try Rule.Application.Compose.path(root)
            var last = ""
            for attempt in 1...tries {
                do throws(Rule::Rule.Error) {
                    try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                        remove(root)
                        try Rule.Application.Compose.make(root)
                        do throws(Git.Client.Error) {
                            let client = Git.Client()
                            try client.initialize(at: path, worktree: .created)
                            try client.fetch(
                                address,
                                object: object,
                                into: try Self.reference("refs/remotes/origin/main"),
                                depth: .one,
                                at: path
                            )
                            try client.checkout(detached: object, at: path)
                            try client.branch("main", at: object, in: path)
                            try client.remote("origin", url: origin, at: path)
                        } catch {
                            throw .repository(Self.text(error))
                        }
                    }
                    return
                } catch {
                    last = "\(error)"
                }
                if attempt < tries {
                    do { try await clock.sleep(for: .seconds(attempt * 5)) } catch {}
                }
            }
            remove(root)
            throw .repository("cannot fetch \(head.owner)/\(name) at \(sha): \(last)")
        }

        static func reference(_ name: Swift.String) throws(Git.Client.Error) -> Git.Ref.Name {
            do throws(Git.Ref.Name.Error) {
                return try Git.Ref.Name(name)
            } catch {
                throw .object(name)
            }
        }

        static func remove(_ text: Swift.String) {
            let path: File.Path
            do { path = try Rule.Application.Compose.path(text) } catch { return }
            guard File.System.Stat.exists(at: path) else { return }
            do { try File.System.Delete.delete(at: path, contents: .deleted) } catch {}
        }
    }

    extension Rule.Application.Sweep {
        static func deepen(_ root: Swift.String, to head: Head, from address: Swift.String) async throws(Rule::Rule.Error) {
            guard let object = Git.Object.ID(rawValue: head.sha) else { throw .repository("\(head.sha) is not a commit") }
            let path = try Rule.Application.Compose.path(root)
            try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                do throws(Git.Client.Error) {
                    try Git.Client().fetch(
                        address,
                        object: object,
                        into: try Self.reference("refs/remotes/origin/main"),
                        depth: Rule.Application.Growth.commits,
                        at: path
                    )
                } catch {
                    throw .repository("cannot fetch the history of \(address): \(error)")
                }
            }
        }

        static func fetch(
            _ names: [Swift.String],
            heads: [Swift.String: Head],
            into directory: Swift.String
        ) async -> [(name: Swift.String, error: Swift.String)] {
            let outcomes: [Swift.String?] = await Async.Fanout(jobs: 16).map(names) { name in
                guard let head = heads[name] else { return "the heads do not name it" }
                do throws(Rule::Rule.Error) {
                    try await fetch(name, at: head, into: directory)
                    return nil
                } catch {
                    return "\(error)"
                }
            }
            return zip(names, outcomes).compactMap { name, error in error.map { (name, $0) } }
        }
    }

    extension Rule.Application.Sweep {

        package static var configuration: Command::Command.Configuration {
            .init(
                name: "sweep",
                abstract:
                    "The steps of the fleet sweep: heads, fetch, graph, plan, groups, part, lint, checks, reports, choose, package, reason, harness, push, expectations, lint-id, claim, keep, probe, fixture, judge, alarm, settle, moved, start, loosened, harness-record, last, going, devices, macos, credential, skip, expiry, checkout, build, within, failures, database, server, reader, reuse, remember and list."
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Subcommand.Group {
                    Command::Command.Subcommand.Case(
                        "heads",
                        help: .init(abstract: "Write the head of main of every public repository the sweeps read."),
                        initial: { .init() },
                        map: Self.heads
                    )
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
                        help: .init(abstract: "Run the checks allocations and validate of the repositories of one shard at the sweep's heads."),
                        initial: { .init() },
                        map: Self.checks
                    )
                    Command::Command.Subcommand.Case(
                        "reports",
                        help: .init(abstract: "Run the checks interface, readme, coverage, laws and conformances of the repositories of one shard at the sweep's heads."),
                        initial: { .init() },
                        map: Self.reports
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
                        "reason",
                        help: .init(abstract: "Give each red result of a sweep the reason its log states."),
                        initial: { .init() },
                        map: Self.reason
                    )
                    Command::Command.Subcommand.Case(
                        "harness",
                        help: .init(abstract: "Change the repositories one part of a sweep tests with a tool, and keep each change only when it is proven."),
                        initial: { .init() },
                        map: Self.harness
                    )
                    Command::Command.Subcommand.Case(
                        "push",
                        help: .init(abstract: "Push each change the harness kept to its repository's main, while main stands where the change was proven."),
                        initial: { .init() },
                        map: Self.push
                    )
                    Command::Command.Subcommand.Case(
                        "readmes",
                        help: .init(abstract: "Commit each README a sweep generated anew to its repository's main, and say so in the sweep's lines."),
                        initial: { .init() },
                        map: Self.readmes
                    )
                    Command::Command.Subcommand.Case(
                        "expectations",
                        help: .init(abstract: "Name each test expectation that the commits of a range remove or loosen, and whether each commit's message names it."),
                        initial: { .init() },
                        map: Self.expectations
                    )
                    Command::Command.Subcommand.Case(
                        "lint-id",
                        help: .init(abstract: "Print the id of rule's lint rules at a commit of rule: the same for commits that lint alike."),
                        initial: { .init() },
                        map: Self.lintID
                    )
                    Command::Command.Subcommand.Case(
                        "claim",
                        help: .init(abstract: "Claim the start of a platform's whole sweep on one kind of runner, at least an hour after the last."),
                        initial: { .init() },
                        map: Self.claim
                    )
                    Command::Command.Subcommand.Case(
                        "keep",
                        help: .init(abstract: "Commit every change in a checkout of the branch that keeps the records, and push it."),
                        initial: { .init() },
                        map: Self.keep
                    )
                    Command::Command.Subcommand.Case(
                        "probe",
                        help: .init(abstract: "Write the work of a probe: one part that tests one repository at a commit that does not exist."),
                        initial: { .init() },
                        map: Self.probe
                    )
                    Command::Command.Subcommand.Case(
                        "fixture",
                        help: .init(abstract: "Write the work of the package that must fail."),
                        initial: { .init() },
                        map: Self.fixture
                    )
                    Command::Command.Subcommand.Case(
                        "judge",
                        help: .init(abstract: "Decide whether a run of a check measured."),
                        initial: { .init() },
                        map: Self.judge
                    )
                    Command::Command.Subcommand.Case(
                        "alarm",
                        help: .init(abstract: "Open, update or close the issue of a check that does not measure."),
                        initial: { .init() },
                        map: Self.alarm
                    )
                    Command::Command.Subcommand.Case(
                        "settle",
                        help: .init(abstract: "Hold a sweep's results against the runs before: a test that failed and passed on the same content is unstable."),
                        initial: { .init() },
                        map: Self.settle
                    )
                    Command::Command.Subcommand.Case(
                        "moved",
                        help: .init(abstract: "Name the repositories whose pushed head differs from the head a census holds."),
                        initial: { .init() },
                        map: Self.moved
                    )
                    Command::Command.Subcommand.Case(
                        "start",
                        help: .init(abstract: "Start the sweeps whose earlier run has completed, with census=true."),
                        initial: { .init() },
                        map: Self.start
                    )
                    Command::Command.Subcommand.Case(
                        "loosened",
                        help: .init(abstract: "Name the test expectations removed or loosened since the last sweep, in each repository that moved."),
                        initial: { .init() },
                        map: Self.loosened
                    )
                    Command::Command.Subcommand.Case(
                        "harness-record",
                        help: .init(abstract: "Write the record of a run of the harness from its results and its pushes."),
                        initial: { .init() },
                        map: Self.harnessRecord
                    )
                    Command::Command.Subcommand.Case(
                        "last",
                        help: .init(abstract: "Write the state of a platform's last sweep, from the branch sweeps."),
                        initial: { .init() },
                        map: Self.last
                    )
                    Command::Command.Subcommand.Case(
                        "going",
                        help: .init(abstract: "Say whether a sweep that census's run started goes on: only when no earlier run of it is still going."),
                        initial: { .init() },
                        map: Self.going
                    )
                    Command::Command.Subcommand.Case(
                        "devices",
                        help: .init(abstract: "Check the input of a sweep of Apple's devices and write its platforms as a JSON array."),
                        initial: { .init() },
                        map: Self.devices
                    )
                    Command::Command.Subcommand.Case(
                        "macos",
                        help: .init(abstract: "Run one task of the workflow macos on a package and write what it found."),
                        initial: { .init() },
                        map: Self.macos
                    )
                    Command::Command.Subcommand.Case(
                        "credential",
                        help: .init(abstract: "A git credential helper for the private repositories of rule-codes and rule-works."),
                        initial: { .init() },
                        map: Self.credential
                    )
                    Command::Command.Subcommand.Case(
                        "skip",
                        help: .init(abstract: "Decide whether a sweep runs, and whether it is the night's whole sweep."),
                        initial: { .init() },
                        map: Self.skip
                    )
                    Command::Command.Subcommand.Case(
                        "expiry",
                        help: .init(abstract: "Compare the day a secret's token expires with today, by GitHub's clock."),
                        initial: { .init() },
                        map: Self.expiry
                    )
                    Command::Command.Subcommand.Case(
                        "checkout",
                        help: .init(abstract: "Check out the branch that keeps the records into a worktree of the current checkout."),
                        initial: { .init() },
                        map: Self.checkout
                    )
                    Command::Command.Subcommand.Case(
                        "build",
                        help: .init(abstract: "Build one product of a repository at one commit, as a file that runs on the runner."),
                        initial: { .init() },
                        map: Self.build
                    )
                    Command::Command.Subcommand.Case(
                        "within",
                        help: .init(abstract: "Run a program of the working folder in a Docker image, and give what it writes back to the caller."),
                        initial: { .init() },
                        map: Self.within
                    )
                    Command::Command.Subcommand.Case(
                        "failures",
                        help: .init(abstract: "Print the lines of the logs that name a failed test, so that the job's log shows them."),
                        initial: { .init() },
                        map: Self.failures
                    )
                    Command::Command.Subcommand.Case(
                        "database",
                        help: .init(abstract: "Start a PostgreSQL server in Docker on the runner's network, and wait until it answers."),
                        initial: { .init() },
                        map: Self.database
                    )
                    Command::Command.Subcommand.Case(
                        "server",
                        help: .init(abstract: "Build a server for static Linux at the newest head of every package it uses, and name the packages that fail."),
                        initial: { .init() },
                        map: Self.server
                    )
                    Command::Command.Subcommand.Case(
                        "reader",
                        help: .init(abstract: "Choose the commit of census whose reader the live server accepts."),
                        initial: { .init() },
                        map: Self.reader
                    )
                    Command::Command.Subcommand.Case(
                        "reuse",
                        help: .init(abstract: "Say which repositories need no run, since a stored result has their present measurement key."),
                        initial: { .init() },
                        map: Self.reuse
                    )
                    Command::Command.Subcommand.Case(
                        "remember",
                        help: .init(abstract: "Keep the results of a sweep for the reuse of a later one."),
                        initial: { .init() },
                        map: Self.remember
                    )
                    Command::Command.Subcommand.Case(
                        "list",
                        help: .init(abstract: "Put a list of commits where a sweep can measure it, and print the digest that names it."),
                        initial: { .init() },
                        map: Self.list
                    )
                }
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            switch self {
            case .heads(var command):
                try await command.run()
                self = .heads(command)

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

            case .reports(var command):
                try await command.run()
                self = .reports(command)

            case .choose(var command):
                try await command.run()
                self = .choose(command)

            case .package(var command):
                try await command.run()
                self = .package(command)

            case .reason(var command):
                try await command.run()
                self = .reason(command)

            case .harness(var command):
                try await command.run()
                self = .harness(command)

            case .push(var command):
                try await command.run()
                self = .push(command)

            case .readmes(var command):
                try await command.run()
                self = .readmes(command)

            case .expectations(var command):
                try await command.run()
                self = .expectations(command)

            case .lintID(var command):
                try await command.run()
                self = .lintID(command)

            case .claim(var command):
                try await command.run()
                self = .claim(command)

            case .keep(var command):
                try await command.run()
                self = .keep(command)

            case .probe(var command):
                try await command.run()
                self = .probe(command)

            case .fixture(var command):
                try await command.run()
                self = .fixture(command)

            case .judge(var command):
                try await command.run()
                self = .judge(command)

            case .alarm(var command):
                try await command.run()
                self = .alarm(command)

            case .settle(var command):
                try await command.run()
                self = .settle(command)

            case .moved(var command):
                try await command.run()
                self = .moved(command)

            case .start(var command):
                try await command.run()
                self = .start(command)

            case .loosened(var command):
                try await command.run()
                self = .loosened(command)

            case .harnessRecord(var command):
                try await command.run()
                self = .harnessRecord(command)

            case .last(var command):
                try await command.run()
                self = .last(command)

            case .going(var command):
                try await command.run()
                self = .going(command)

            case .devices(var command):
                try await command.run()
                self = .devices(command)

            case .macos(var command):
                try await command.run()
                self = .macos(command)

            case .credential(var command):
                try await command.run()
                self = .credential(command)

            case .skip(var command):
                try await command.run()
                self = .skip(command)

            case .expiry(var command):
                try await command.run()
                self = .expiry(command)

            case .checkout(var command):
                try await command.run()
                self = .checkout(command)

            case .build(var command):
                try await command.run()
                self = .build(command)

            case .within(var command):
                try await command.run()
                self = .within(command)

            case .failures(var command):
                try await command.run()
                self = .failures(command)

            case .database(var command):
                try await command.run()
                self = .database(command)

            case .server(var command):
                try await command.run()
                self = .server(command)

            case .reader(var command):
                try await command.run()
                self = .reader(command)

            case .reuse(var command):
                try await command.run()
                self = .reuse(command)

            case .remember(var command):
                try await command.run()
                self = .remember(command)

            case .list(var command):
                try await command.run()
                self = .list(command)
            }
        }
    }
#endif
