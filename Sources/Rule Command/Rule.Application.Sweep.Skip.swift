#if Command
    package import Command
    import Console
    import Environment
    import File_System
    import JSON
    import Process
    package import Rule
    import Rule_Composition
    import Rule_Sweep

    extension Rule.Application.Sweep {
        package struct Skip: Sendable, Command::Command.`Protocol` {
            package var work: Swift.String
            package var platform: Swift.String
            package var kind: Swift.String
            package var repository: Swift.String
            package var only: [Swift.String]
            package var lint: Swift.Bool
            package var force: Swift.Bool
            package var relint: Swift.Bool
            package var census: Swift.Bool
            package var night: Swift.Int
            package var window: Swift.Int
            package var every: Swift.Int

            package init(
                work: Swift.String = "work",
                platform: Swift.String = "",
                kind: Swift.String = "",
                repository: Swift.String = "",
                only: [Swift.String] = [],
                lint: Swift.Bool = false,
                force: Swift.Bool = false,
                relint: Swift.Bool = false,
                census: Swift.Bool = false,
                night: Swift.Int = -1,
                window: Swift.Int = -1,
                every: Swift.Int = 0
            ) {
                self.work = work
                self.platform = platform
                self.kind = kind
                self.repository = repository
                self.only = only
                self.lint = lint
                self.force = force
                self.relint = relint
                self.census = census
                self.night = night
                self.window = window
                self.every = every
            }
        }
    }

    extension Rule.Application.Sweep.Skip {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "skip",
                abstract: "Decide whether a sweep runs, and whether it is the night's whole sweep.",
                discussion: """
                    It writes <work>/last.json (the platform's state after its last sweep, as rule codes sweep last) and \
                    <work>/lintid (the id of the lint rules of rule's newest commit, as rule codes sweep lint-id), and \
                    chooses as rule codes sweep choose. It writes <work>/owed.txt, the repositories that did not run for lack of \
                    time in the last sweep's record. The sweep is skipped when no lint is owed and no head moved, \
                    unless --force, --relint or --only is given. A sweep census started (--census) is the night's whole \
                    sweep when no whole sweep of the platform started since the hour --night last passed, as \
                    whole/<platform> on the branch sweeps says; it then claims its start as rule codes sweep claim, and \
                    is skipped when another whole sweep on the same --kind of runner started less than an hour ago. A \
                    narrow sweep census started is skipped outside the three hours from --window, and within --every \
                    hours of the last sweep's start. GitHub's clock gives the time. A night's whole sweep is full, and reuses no stored result, when the last \
                    full one started 156 hours ago or more (full/<platform> of the branch sweeps). It writes skip=true|false, \
                    whole=true|false and full=true|false to GITHUB_OUTPUT, and prints them when that is not set. The exit status is 0, or 2 \
                    when the work directory could not be written or the heads could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The sweep's work directory, which holds heads.json (default: work)."))
                Command::Command.Option(\.platform, name: .long(.literal("platform")), placeholder: "platform", help: .init(abstract: "The platform of the sweep."))
                Command::Command.Option(\.kind, name: .long(.literal("kind")), placeholder: "kind", help: .init(abstract: "The kind of runner: linux, macos or windows."))
                Command::Command.Option(
                    \.repository,
                    name: .long(.literal("repository")),
                    placeholder: "owner/name",
                    help: .init(abstract: "The repository whose branch sweeps holds the state (default: GITHUB_REPOSITORY).")
                )
                Command::Command.Option<Self, Swift.String>.Many(
                    \.only,
                    name: .long(.literal("only")),
                    placeholder: "repository",
                    help: .init(abstract: "The sweep runs for this repository only, and others named so. Repeat it.")
                )
                Command::Command.Flag(\.lint, name: .long(.literal("lint")), help: .init(abstract: "The sweep lints: a lint owed keeps it from being skipped."))
                Command::Command.Flag(\.force, name: .long(.literal("force")), help: .init(abstract: "Run also when no head moved."))
                Command::Command.Flag(\.relint, name: .long(.literal("relint")), help: .init(abstract: "Run to lint every repository."))
                Command::Command.Flag(\.census, name: .long(.literal("census")), help: .init(abstract: "Census's run started the sweep."))
                Command::Command.Option(\.night, name: .long(.literal("night")), placeholder: "hour", help: .init(abstract: "The UTC hour from which the night's whole sweep is owed; -1 for none."))
                Command::Command.Option(
                    \.window,
                    name: .long(.literal("window")),
                    placeholder: "hour",
                    help: .init(abstract: "The UTC hour from which a narrow sweep census started runs, for three hours; -1 for any hour.")
                )
                Command::Command.Option(
                    \.every,
                    name: .long(.literal("every")),
                    placeholder: "hours",
                    help: .init(abstract: "The hours that pass between the starts of narrow sweeps census started; 0 for no wait.")
                )
            }
        }

        package struct Decision: Sendable, Equatable {
            package var skip: Swift.Bool
            package var whole: Swift.Bool
            package var lines: [Swift.String]
        }

        package func idle(owed: Swift.Int, moved: Swift.Bool) -> Swift.Bool {
            !force && !relint && only.allSatisfy(\.isEmpty) && owed == 0 && !moved
        }

        package func night(now: Swift.Int) -> Swift.Int {
            let today = now - (now % 86_400 + 86_400) % 86_400
            let start = today + night * 3_600
            return start > now ? start - 86_400 : start
        }

        package func owesWhole(skip: Swift.Bool, lastWhole: Swift.Int?, now: Swift.Int) -> Swift.Bool {
            !skip && night >= 0 && census && only.allSatisfy(\.isEmpty) && (lastWhole ?? Swift.Int.min) < night(now: now)
        }

        package static func owesFull(last: Swift.Int?, now: Swift.Int) -> Swift.Bool {
            last.map { now - $0 >= 156 * 3_600 } ?? true
        }

        package func decide(
            owed: Swift.Int,
            moved: Swift.Bool,
            record: Swift.String,
            started: Swift.Int?,
            lastWhole: (text: Swift.String, seconds: Swift.Int?)?,
            now: Swift.Int,
            claimed: Swift.Bool
        ) -> Decision {
            var decision = Decision(skip: false, whole: false, lines: [])
            if idle(owed: owed, moved: moved) {
                decision.skip = true
                decision.lines.append("No head moved since the last sweep (\(record)).")
            }
            if owesWhole(skip: decision.skip, lastWhole: lastWhole?.seconds, now: now) {
                let last = lastWhole.map(\.text) ?? "no known time"
                let start = night(now: now)
                decision.lines.append("Whole: the last whole sweep started at \(last), before the night of \(Rule.Application.Sweep.Claim.text(start) ?? "\(start)").")
                if claimed {
                    decision.whole = true
                } else {
                    decision.skip = true
                }
            }
            let hour = (now % 86_400 + 86_400) % 86_400 / 3_600
            if !decision.skip && !decision.whole && window >= 0 && census && (hour - window + 24) % 24 >= 3 {
                decision.skip = true
                decision.lines.append("It is \(hour):00 UTC; this sweep starts from \(window):00 to three hours later.")
            }
            if !decision.skip && !decision.whole && every != 0 && census, let started, now - started < every * 3_600 {
                decision.skip = true
                let text = Rule.Application.Sweep.Claim.text(started) ?? "\(started)"
                decision.lines.append("The last sweep started at \(text), less than \(every) hours ago.")
            }
            return decision
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let named = repository.isEmpty ? (Environment.read("GITHUB_REPOSITORY") ?? "") : repository
            let owner = named.isEmpty ? "\(Rule.organization)/.github" : named
            do throws(Rule::Rule.Error) {
                guard !platform.isEmpty else { throw .configuration("--platform names no platform") }
                try Rule.Application.Compose.make(work)
                var last = Rule.Application.Sweep.Last(platform: platform, repository: owner, into: "\(work)/last.json")
                try await last.run()
                let identity = try await Self.identity(work: work)
                print("rule's lint rules have the id \(identity)")
                try Rule.Application.Compose.write(identity + "\n", at: "\(work)/lintid")
                let heads = try Rule.Application.Sweep.heads("\(work)/heads.json").mapValues(\.sha)
                var state: JSON = .null
                do { state = try Rule.Application.Sweep.read("\(work)/last.json") } catch {}
                let choice = Rule::Rule.Sweep.Choice(
                    heads: heads,
                    names: lint ? heads.keys.sorted() : [],
                    state: state,
                    identity: identity,
                    only: [],
                    relint: false
                )
                print("moved=\(choice.moved) owed=\(choice.owed.count)")
                let whole = await Rule.Application.Sweep.Claim.gh([
                    "api", "-i", "-H", "Accept: application/vnd.github.raw", "repos/\(owner)/contents/whole/\(platform)?ref=sweeps",
                ])
                let parts = Rule.Application.Sweep.Claim.split(whole.out)
                guard let now = Rule.Application.Sweep.Claim.date(headers: parts.headers) else {
                    throw .process("GitHub's clock could not be read from repos/\(owner)")
                }
                let text = whole.code == 0 ? Swift.String(parts.body.filter { !$0.isWhitespace }) : ""
                let lastWhole: (text: Swift.String, seconds: Swift.Int?)? =
                    text.isEmpty ? nil : (text, Rule.Application.Sweep.Claim.seconds(text))
                let record = Swift.String(state["record"])
                let started = Rule.Application.Sweep.Claim.seconds(Swift.String(state["started"]))
                let unrun = await Self.owed(record: record, repository: owner)
                try Rule.Application.Compose.write(unrun.joined(separator: "\n") + "\n", at: "\(work)/owed.txt")
                print("owed=\(unrun.count) to test first: they did not run for lack of time in the last sweep")
                var claimed = true
                if owesWhole(skip: idle(owed: choice.owed.count, moved: choice.moved), lastWhole: lastWhole?.seconds, now: now) {
                    var claim = Rule.Application.Sweep.Claim(kind: kind, platform: platform, repository: owner)
                    claimed = await claim.claimed()
                }
                let result = decide(
                    owed: choice.owed.count,
                    moved: choice.moved,
                    record: record,
                    started: started,
                    lastWhole: lastWhole,
                    now: now,
                    claimed: claimed
                )
                for line in result.lines { print(line) }
                let measured = await Rule.Application.Sweep.Claim.gh([
                    "api", "-H", "Accept: application/vnd.github.raw", "repos/\(owner)/contents/full/\(platform)?ref=sweeps",
                ])
                let full = result.whole && Self.owesFull(last: measured.code == 0 ? Rule.Application.Sweep.Claim.seconds(Swift.String(measured.out.filter { !$0.isWhitespace })) : nil, now: now)
                if full { print("Full: a week has passed since everything was measured; no stored result is reused.") }
                try Rule.Application.Sweep.output(["whole=\(result.whole)", "full=\(full)", "skip=\(result.skip)"])
            } catch {
                Console.Output.error("rule codes sweep skip: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        static func owed(record: Swift.String, repository: Swift.String) async -> [Swift.String] {
            guard record.hasPrefix("records/") else { return [] }
            do throws(any Swift.Error) {
                let text = try await Rule.Application.Sweep.Heads.gh(["api", "-H", "Accept: application/vnd.github.raw", "repos/\(repository)/contents/\(record)?ref=sweeps"])
                return Rule::Rule.Sweep.Owed(record: try JSON.parse(text)).names
            } catch {
                Console.Output.error("\(record) of \(repository) cannot be read; nothing is owed first: \(error)\n")
                return []
            }
        }

        static func identity(work: Swift.String) async throws(Rule::Rule.Error) -> Swift.String {
            let end = Swift.ContinuousClock.now.advanced(by: .seconds(600))
            let bare = "\(work)/rule.git"
            if !File.System.Stat.exists(at: try Rule.Application.Compose.path(bare)) {
                let clone = try await Rule.Application.Sweep.step(
                    ["git", "clone", "-q", "--bare", "--filter=blob:none", "--single-branch", "--depth", "1", "https://github.com/\(Rule.organization)/rule", bare],
                    until: end
                )
                guard clone.code == 0 else { throw .process("rule could not be cloned: \(clone.err)") }
            }
            let tree = try await Rule.Application.Sweep.step(["git", "-C", bare, "ls-tree", "-r", "HEAD"], until: end)
            guard tree.code == 0 else { throw .process("rule's tree could not be read: \(tree.err)") }
            return Rule::Rule.Sweep.Lint.Identity.id(listing: tree.out)
        }
    }
#endif
