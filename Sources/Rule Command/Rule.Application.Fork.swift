#if Command
    package import Command
    import Environment
    import File_System
    import Git
    import Git_Client
    import JSON
    import Package_Manager
    import Package_Manager_Model
    import Process
    package import Rule
    import Rule_Composition
    import Rule_Fork
    import Rule_Linter_Rule_Manifest
    import Rule_Source
    import Rule_Source_Workspace

    extension Rule.Application {
        package enum Fork: Sendable, Command::Command.`Protocol` {
            case closure(Closure)
            case eval(Eval)
            case follow(Follow)
            case input(Input)
            case oracle(Oracle)
            case own(Own)
            case surface(Surface)
            case grew(Grew)
            case upstreams(Upstreams)
            case issues(Issues)
        }
    }

    extension Rule.Application.Fork {
        package static var configuration: Command::Command.Configuration {
            .init(name: "fork", abstract: "Check a fork against the library from outside whose API it gives.")
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Subcommand.Group {
                    Command::Command.Subcommand.Case(
                        "closure",
                        help: .init(abstract: "Print the upstream packages that must be forked before an upstream, bottom-up."),
                        initial: { .init() },
                        map: Self.closure
                    )
                    Command::Command.Subcommand.Case(
                        "eval",
                        help: .init(abstract: "Build, test and time a fork at one revision, and print one JSON report."),
                        initial: { .init() },
                        map: Self.eval
                    )
                    Command::Command.Subcommand.Case(
                        "follow",
                        help: .init(abstract: "Take a new tag of the upstream into a fork: its tests, and the fork's sources."),
                        initial: { .init() },
                        map: Self.follow
                    )
                    Command::Command.Subcommand.Case(
                        "oracle",
                        help: .init(abstract: "Build and run the upstream's tests against the fork, and write each gap."),
                        initial: { .init() },
                        map: Self.oracle
                    )
                    Command::Command.Subcommand.Case(
                        "input",
                        help: .init(abstract: "Give the fork and its original the same input from a seed, and compare what comes out."),
                        initial: { .init() },
                        map: Self.input
                    )
                    Command::Command.Subcommand.Case(
                        "own",
                        help: .init(abstract: "Count the fork's own code beside its upstream's."),
                        initial: { .init() },
                        map: Self.own
                    )
                    Command::Command.Subcommand.Case(
                        "surface",
                        help: .init(abstract: "Compare the fork's public API with its upstream's, and write each difference."),
                        initial: { .init() },
                        map: Self.surface
                    )
                    Command::Command.Subcommand.Case(
                        "grew",
                        help: .init(abstract: "Name the forks whose upstream has a tag newer than the version the fork matches."),
                        initial: { .init() },
                        map: Self.grew
                    )
                    Command::Command.Subcommand.Case(
                        "upstreams",
                        help: .init(abstract: "Compare each fork that grew with its upstream's newest tag."),
                        initial: { .init() },
                        map: Self.upstreams
                    )
                    Command::Command.Subcommand.Case(
                        "issues",
                        help: .init(abstract: "Open an issue on each fork for each newer tag of its upstream."),
                        initial: { .init() },
                        map: Self.issues
                    )
                }
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            switch self {
            case .closure(var command):
                try await command.run()
                self = .closure(command)

            case .eval(var command):
                try await command.run()
                self = .eval(command)

            case .follow(var command):
                try await command.run()
                self = .follow(command)

            case .oracle(var command):
                try await command.run()
                self = .oracle(command)

            case .input(var command):
                try await command.run()
                self = .input(command)

            case .own(var command):
                try await command.run()
                self = .own(command)

            case .surface(var command):
                try await command.run()
                self = .surface(command)

            case .grew(var command):
                try await command.run()
                self = .grew(command)

            case .upstreams(var command):
                try await command.run()
                self = .upstreams(command)

            case .issues(var command):
                try await command.run()
                self = .issues(command)
            }
        }
    }

    extension Rule.Application.Fork {
        static func subject(
            of directory: Swift.String,
            inventory: Swift.String
        ) async throws(Rule::Rule.Error) -> (subject: Rule::Rule.Fork.Oracle.Subject, checkout: Swift.String) {
            let checkout = try Rule.Application.Rename.resolved(directory)
            let git = Git.Client()
            let remote: Swift.String
            let revision: Swift.String
            do throws(Git.Client.Error) {
                remote = try git.remote("origin", at: checkout)
                revision = try git.head(at: checkout).description
            } catch {
                throw .repository("cannot read the Git checkout at \(checkout): \(error)")
            }
            guard let repository = Rule::Rule.Source.Workspace.repository(remote: remote) else {
                throw .repository("cannot tell the repository from origin's URL \(remote); expected …/owner/name")
            }
            let row = try await Rule.Inventory.obtain(inventory)["\(repository)"]
            guard let row, row.kind == "fork", let upstream = row.upstream, let matches = row.matches else {
                throw .configuration("rule.codes' inventory states no fork \(repository) with an upstream and the version it matches")
            }
            let subject = Rule::Rule.Fork.Oracle.Subject(
                repository: "\(repository)",
                revision: revision,
                upstream: upstream,
                matches: matches
            )
            return (subject, "\(checkout)")
        }

        static func work(_ stated: Swift.String, tool: Swift.String, for repository: Swift.String) throws(Rule::Rule.Error) -> Swift.String {
            var base = stated
            if base.isEmpty {
                base = Environment.read("TMPDIR") ?? "/tmp"
                while base.count > 1, base.hasSuffix("/") { base.removeLast() }
                base += "/rule-fork-\(tool)"
            }
            let text = "\(base)/\(repository.replacing("/", with: "-"))"
            try Rule.Application.Compose.make(text)
            return "\(try Rule.Application.Rename.resolved(text))"
        }

        static func clone(_ upstream: Swift.String, at version: Swift.String, to directory: Swift.String) throws(Rule::Rule.Error) {
            let path = try Rule.Application.Compose.path(directory)
            var last = ""
            for tag in [version, "v\(version)"] {
                Rule.Application.Sweep.remove(directory)
                guard let branch = Git.Branch(rawValue: tag) else {
                    last = "\(tag) is not a name Git takes for a tag"
                    continue
                }
                do throws(Git.Client.Error) {
                    try Git.Client().clone(upstream, branch: branch, depth: .one, to: path)
                    return
                } catch {
                    last = "\(error)"
                }
            }
            throw .repository("cannot clone \(upstream) at the tag \(version) or v\(version): \(last)")
        }
    }

    extension Rule.Application.Fork {
        static func accepted(of checkout: Swift.String) -> Rule::Rule.Fork.Accepted {
            guard let readme = Rule.CI.Command.text(atPath: "\(checkout)/README.md") else { return .init() }
            return Rule::Rule.Fork.Accepted(readme: readme)
        }

        static func lines(
            _ accepted: Rule::Rule.Fork.Accepted,
            stale: [Rule::Rule.Fork.Difference],
            of subject: Rule::Rule.Fork.Oracle.Subject
        ) -> Swift.String {
            for difference in stale + accepted.unchecked { print(difference.message) }
            return (stale + accepted.unchecked).map { $0.json(of: subject).serialize() + "\n" }.joined()
        }
    }

    extension Rule.Application.Fork {
        typealias Issue = Rule.Application.Lint.Growth.Issue

        static func unfinished(
            _ accepted: Rule::Rule.Fork.Accepted,
            of subject: Rule::Rule.Fork.Oracle.Subject,
            inventory: Swift.String,
            tool: Swift.String
        ) async throws(Rule::Rule.Error) -> (lines: Swift.String, failed: Swift.Bool) {
            guard !accepted.fallbacks.isEmpty else { return ("", false) }
            let packages = try await Rule.Inventory.obtain(inventory)
            let fallbacks = await Self.fallbacks(of: accepted, packages: packages)
            for fallback in fallbacks { print(fallback.message) }
            if let summary = Rule::Rule.Fork.Fallback.summary(fallbacks, of: subject) {
                print("rule codes fork \(tool): \(summary)")
            }
            return (fallbacks.map { $0.json(of: subject).serialize() + "\n" }.joined(), fallbacks.contains(where: \.standing.fails))
        }

        static func fallbacks(
            of accepted: Rule::Rule.Fork.Accepted,
            packages: Rule::Rule.Inventory,
            state: @Sendable (Issue) async -> Issue.State = { await Self.state(of: $0) }
        ) async -> [Rule::Rule.Fork.Fallback] {
            var states: [Issue: Issue.State] = [:]
            var fallbacks: [Rule::Rule.Fork.Fallback] = []
            for difference in accepted.fallbacks {
                var standings: [Rule::Rule.Fork.Fallback.Standing] = []
                for issue in Issue.named(in: difference.text) + Issue.linked(in: difference.text) {
                    let name = "\(issue.repository)#\(issue.number)"
                    guard Self.isPackage(issue.repository, in: packages) else {
                        standings.append(.foreign(name))
                        continue
                    }
                    let found: Issue.State = if let known = states[issue] { known } else { await state(issue) }
                    states[issue] = found
                    switch found {
                    case .open: standings.append(.open(name))
                    case .closed: standings.append(.closed(name))
                    case .unread: standings.append(.unread(name))
                    }
                }
                fallbacks.append(.init(difference: difference, standing: .init(among: standings)))
            }
            return fallbacks
        }

        static func isPackage(_ repository: Swift.String, in packages: Rule::Rule.Inventory) -> Swift.Bool {
            guard let row = packages[repository], !row.archived else { return false }
            return row.repository.owner.lowercased() == "rule-codes" && row.kind != "control" && row.kind != "none"
        }

        static func state(of issue: Issue) async -> Issue.State {
            let state = await Issue.state(of: issue)
            guard state == .unread else { return state }
            let address = "https://api.github.com/repos/\(issue.repository)/issues/\(issue.number)"
            do throws(Rule::Rule.Error) {
                let answer = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in try Rule.Inventory.attempt(address) }
                return Self.state(answer: answer.text, said: answer.said)
            } catch {
                return .unread
            }
        }

        static func state(answer: Swift.String?, said: Swift.String) -> Issue.State {
            guard let answer else { return said.contains("returned error: 404") ? .closed : .unread }
            return Rule.Application.Sweep.Start.parsed(answer).flatMap { Issue.State(rawValue: Swift.String($0["state"])) } ?? .unread
        }
    }

    extension Rule.Application.Fork {
        static func standing(
            _ standing: Rule::Rule.Repository.Standing,
            of row: Rule::Rule.Inventory.Row?,
            at root: Swift.String
        ) -> (standing: Rule::Rule.Repository.Standing, line: Swift.String?) {
            guard standing.fork, let row else { return (standing, nil) }
            let traits = defaults(standing, of: row)
            guard let upstream = row.upstream else { return traits }
            let surface = surface(traits.standing, of: row, from: upstream, at: root)
            let lines = [traits.line, surface.line].compactMap { $0 }
            return (surface.standing, lines.isEmpty ? nil : lines.joined(separator: "\n"))
        }

        private static func defaults(
            _ standing: Rule::Rule.Repository.Standing,
            of row: Rule::Rule.Inventory.Row
        ) -> (standing: Rule::Rule.Repository.Standing, line: Swift.String?) {
            guard let upstream = row.upstream, let matches = row.matches else {
                return (
                    standing,
                    "rule codes lint: cannot read an upstream's default traits: rule.codes' inventory states no upstream and matched "
                        + "version for \(row.repository)"
                )
            }
            let directory: Swift.String
            do throws(Rule::Rule.Error) {
                directory = try work("", tool: "upstream", for: row.repository.description)
                try clone(upstream, at: matches, to: directory)
            } catch {
                return (standing, "rule codes lint: cannot read the default traits of \(upstream) \(matches): \(error)")
            }
            defer { Rule.Application.Sweep.remove(directory) }
            guard let manifest = Rule.CI.Command.text(atPath: "\(directory)/Package.swift") else {
                return (standing, "rule codes lint: \(upstream) \(matches) has no readable Package.swift")
            }
            guard let defaults = Manifest.defaults(in: manifest) ?? computed(at: directory) else {
                return (standing, "rule codes lint: \(upstream) \(matches) states no one list of default traits")
            }
            return (standing.with(defaults: defaults), nil)
        }

        private static func computed(at directory: Swift.String) -> Swift.Set<Swift.String>? {
            let output: Process.Output
            do throws(Process.Error) {
                output = try Process.Spawn.run(
                    .init(
                        executable: Package.Manager.launcher,
                        arguments: ["swift", "package", "--package-path", directory, "dump-package"],
                        stdout: .pipe,
                        stderr: .null
                    )
                )
            } catch {
                return nil
            }
            return defaults(dumped: Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self))
        }

        static func defaults(dumped: Swift.String) -> Swift.Set<Swift.String>? {
            let traits = Rule.Application.Sweep.Start.parsed(dumped)?["traits"].array
            guard let declared = traits?.first(where: { Swift.String($0["name"]) == "default" }) else { return nil }
            return declared["enabledTraits"].array.map { Swift.Set($0.compactMap { Swift.String($0) }) }
        }

        private static func surface(
            _ standing: Rule::Rule.Repository.Standing,
            of row: Rule::Rule.Inventory.Row,
            from upstream: Swift.String,
            at root: Swift.String
        ) -> (standing: Rule::Rule.Repository.Standing, line: Swift.String?) {
            guard let baseline = row.baseline else {
                let line = "rule codes lint: rule.codes' inventory states no baseline of \(upstream), so findings on its API count"
                return (standing, line)
            }
            do throws(Rule::Rule.Error) {
                let directory = try work("", tool: "baseline", for: row.repository.description)
                try fetch(upstream, commit: baseline, to: directory)
                defer { Rule.Application.Sweep.remove(directory) }
                let files = try Rule.Application.Fork.Own.sources(of: directory)
                let paths = try Rule.Application.Fork.Own.paths(of: directory, under: "")
                var surface = Rule::Rule.Source.Surface.upstream(of: files, beside: paths)
                let kept = Rule::Rule.Source.Surface.Kept(readme: Rule.CI.Command.text(atPath: "\(root)/README.md") ?? "")
                surface.kept = kept.files(of: files) { Rule.CI.Command.text(atPath: "\(root)/\($0)") }
                return (standing.with(upstream: surface), nil)
            } catch {
                let line = "rule codes lint: cannot read \(upstream) at \(baseline), so findings on its API count: \(error)"
                return (standing, line)
            }
        }

        static func fetch(_ upstream: Swift.String, commit: Swift.String, to directory: Swift.String) throws(Rule::Rule.Error) {
            Rule.Application.Sweep.remove(directory)
            try Rule.Application.Compose.make(directory)
            let path = try Rule.Application.Compose.path(directory)
            guard let object = Git.Object.ID(rawValue: commit), let ref = Git.Ref.Name(rawValue: "refs/heads/baseline") else {
                throw .configuration("\(commit) is not a commit Git names")
            }
            do throws(Git.Client.Error) {
                let git = Git.Client()
                try git.initialize(at: path, worktree: .created)
                try git.fetch(upstream, object: object, into: ref, depth: .one, at: path)
                try git.checkout(detached: object, at: path)
            } catch {
                throw .repository("cannot fetch \(commit) of \(upstream): \(error)")
            }
        }
    }
#endif
