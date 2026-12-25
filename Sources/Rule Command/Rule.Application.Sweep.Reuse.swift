#if Command
    package import Command
    import Console
    import Environment
    import File_System
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition
    import Rule_Sweep
    import Sweep

    extension Rule.Application.Sweep {
        package struct Reuse: Sendable, Command::Command.`Protocol` {
            package var work: Swift.String = "work"
            package var platform: Swift.String = ""
            package var configuration: Swift.String = "debug"
            package var defaults: Swift.Bool = false
            package var package: Swift.Bool = false
            package var flags: [Swift.String] = []
            package var untraited: [Swift.String] = []
            package var compiler: Swift.String = ""
            package var machine: Swift.String = ""
            package var commit: Swift.String = ""
            package var only: [Swift.String] = []
            package var narrow: Swift.Bool = false
            package var full: Swift.Bool = false
            package var open: Swift.String = ""
            package var repository: Swift.String = ""

            package init() {}
        }
    }

    extension Rule.Application.Sweep.Reuse {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "reuse",
                abstract: "Say which repositories of a sweep need no run, since a stored result has their present measurement key.",
                discussion: """
                    It computes the present key of each repository the sweep would test (--only, or with --narrow those \
                    of <work>/tested.txt, else all of <work>/graph.json) from the graph, --compiler, --machine, the \
                    newest release tag of each package from outside, and the revision of the check in rule at --rule-commit \
                    (Rule.Sweep.Method.revision.swift). A change of rule that alters what a sweep runs or how it judges a run \
                    raises that revision; the weekly full measurement reports what a forgotten one hides. A result of results/<platform>.json on the branch sweeps with that key counts: it goes to \
                    <work>/results-reused.jsonl with the run and the date it came from, and the repository is not run. \
                    Only a pass that proves something and a failure are stored. A repository that an earlier run still \
                    measures at the same commit (its plan and heads in a folder of --open) is not run either. The rest goes to \
                    <work>/run.txt. With --full nothing is reused and every repository is run. The exit status is 0, or 2 when the work directory \
                    could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The sweep's work directory (default: work)."))
                Command::Command.Option(\.platform, name: .long(.literal("platform")), placeholder: "platform", help: .init(abstract: "The platform of the sweep, as its record names it."))
                Command::Command.Option(
                    \.configuration,
                    name: .long(.literal("configuration")),
                    placeholder: "name",
                    help: .init(abstract: "debug or release, as the parts build (default: debug).")
                )
                Command::Command.Flag(\.defaults, name: .long(.literal("default-traits")), help: .init(abstract: "The parts build with default traits."))
                Command::Command.Flag(\.package, name: .long(.literal("package")), help: .init(abstract: "Each package is measured by itself, as rule codes sweep package does."))
                Command::Command.Option<Self, Swift.String>.Many(
                    \.flags,
                    name: .long(.literal("flag")),
                    placeholder: "flag",
                    help: .init(abstract: "A flag rule codes sweep package gets. Repeat it.")
                )
                Command::Command.Option<Self, Swift.String>.Many(
                    \.untraited,
                    name: .long(.literal("without-traits")),
                    placeholder: "repository",
                    help: .init(abstract: "The repositories whose default traits only the parts enable. Repeat it.")
                )
                Command::Command.Option(\.compiler, name: .long(.literal("compiler")), placeholder: "text", help: .init(abstract: "What swift --version writes on the machine that measures."))
                Command::Command.Option(\.machine, name: .long(.literal("machine")), placeholder: "name", help: .init(abstract: "The image or machine that measures."))
                Command::Command.Option(\.commit, name: .long(.literal("rule-commit")), placeholder: "commit", help: .init(abstract: "The commit of rule that measures (default: this rule's)."))
                Command::Command.Option<Self, Swift.String>.Many(
                    \.only,
                    name: .long(.literal("only")),
                    placeholder: "repository",
                    help: .init(abstract: "The sweep tests this repository only, and others named so. Repeat it.")
                )
                Command::Command.Flag(\.narrow, name: .long(.literal("narrow")), help: .init(abstract: "The sweep tests the repositories of <work>/tested.txt."))
                Command::Command.Flag(\.full, name: .long(.literal("full")), help: .init(abstract: "Reuse nothing."))
                Command::Command.Option(
                    \.open,
                    name: .long(.literal("open")),
                    placeholder: "directory",
                    help: .init(abstract: "A folder with one folder for each earlier run that is still going, with its plan.json and heads.json.")
                )
                Command::Command.Option(
                    \.repository,
                    name: .long(.literal("repository")),
                    placeholder: "owner/name",
                    help: .init(abstract: "The repository whose branch sweeps holds the results (default: GITHUB_REPOSITORY).")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                guard !platform.isEmpty else { throw .configuration("--platform names no platform") }
                let heads = try Rule.Application.Sweep.heads("\(work)/heads.json")
                let nodes = try Rule.Application.Sweep.graph("\(work)/graph.json")
                let asked = Swift.Set(Rule.Application.Sweep.Part.names(only))
                let tested = narrow && asked.isEmpty ? try Rule.Application.Sweep.owed("\(work)/tested.txt") : asked
                let names = nodes.map(\.name).filter { tested.contains($0) || (tested.isEmpty && !narrow) }
                var reused: [Sweep::Sweep.Result] = []
                if !full, !machine.isEmpty {
                    reused = try await results(of: names, heads: heads, nodes: nodes)
                }
                let done = Swift.Set(reused.map(\.name))
                let going = full ? [:] : try underway(heads: heads).filter { !done.contains($0.key) }
                let left = names.filter { !done.contains($0) && going[$0] == nil }
                try Rule.Application.Compose.write(reused.map { $0.json.serialize() + "\n" }.joined(), at: "\(work)/results-reused.jsonl")
                try Rule.Application.Compose.write(left.joined(separator: "\n") + "\n", at: "\(work)/run.txt")
                for result in reused { print("\(result.name): \(result.detail)") }
                for (name, run) in going.sorted(by: { $0.key < $1.key }) where names.contains(name) { print("\(name): run \(run) still measures this commit") }
                print("\(names.count) repositories: \(reused.count) reused, \(names.count - reused.count - left.count) in an earlier run, \(left.count) to run")
            } catch {
                Console.Output.error("rule codes sweep reuse: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        func underway(heads: [Swift.String: Rule.Application.Sweep.Head]) throws(Rule::Rule.Error) -> [Swift.String: Swift.String] {
            guard !open.isEmpty, File(try Rule.Application.Compose.path(open)).stat.isDirectory else { return [:] }
            var going: [Swift.String: Swift.String] = [:]
            for run in try Rule.Application.Sweep.Graph.entries(of: open).sorted() {
                let folder = "\(open)/\(run)"
                guard File.System.Stat.exists(at: try Rule.Application.Compose.path("\(folder)/plan.json")),
                    File.System.Stat.exists(at: try Rule.Application.Compose.path("\(folder)/heads.json"))
                else { continue }
                let earlier = try Rule.Application.Sweep.heads("\(folder)/heads.json")
                let same = Swift.Set(heads.keys.filter { earlier[$0]?.sha == heads[$0]?.sha })
                for part in Rule::Rule.Composition.Plan(json: try Rule.Application.Sweep.read("\(folder)/plan.json")).parts where !part.members.isEmpty {
                    for name in part.tested where part.members.allSatisfy(same.contains) { going[name] = run }
                }
            }
            return going
        }

        func results(
            of names: [Swift.String],
            heads: [Swift.String: Rule.Application.Sweep.Head],
            nodes: [Rule::Rule.Composition.Plan.Node]
        ) async throws(Rule::Rule.Error) -> [Sweep::Sweep.Result] {
            let named = repository.isEmpty ? (Environment.read("GITHUB_REPOSITORY") ?? "") : repository
            let owner = named.isEmpty ? "\(Rule.organization)/.github" : named
            let stored: Rule::Rule.Sweep.Stored
            do throws(any Swift.Error) {
                let text = try await Rule.Application.Sweep.Heads.gh([
                    "api", "-H", "Accept: application/vnd.github.raw", "repos/\(owner)/contents/results/\(platform).json?ref=sweeps",
                ])
                stored = try .init(json: try JSON.parse(text))
            } catch {
                Console.Output.error("results/\(platform).json of \(owner) cannot be read; nothing is reused: \(error)\n")
                return []
            }
            let check = try await check()
            var outside: Swift.Set<Swift.String> = []
            for name in names {
                for result in stored.results["\(heads[name]?.owner ?? "")/\(name)"] ?? [] {
                    outside.formUnion(Rule::Rule.Sweep.Stored.outside(result.measurement?.outside ?? "").keys)
                }
            }
            var newest: [Swift.String: Swift.String] = [:]
            for each in outside.sorted() {
                let listing = try await Rule.Application.Sweep.step(
                    ["git", "ls-remote", "--tags", "https://github.com/\(each)"],
                    until: Swift.ContinuousClock.now.advanced(by: .seconds(120))
                )
                if listing.code == 0, let tag = Rule::Rule.Sweep.Tag.latest(in: listing.out) { newest[each] = "\(tag.head)" }
            }
            let graph = Swift.Dictionary(nodes.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
            let compiler = Rule.Application.Sweep.Measuring.compiler(in: self.compiler)
            var reused: [Sweep::Sweep.Result] = []
            for name in names {
                guard let head = heads[name],
                    var result = stored.result(of: name, owner: head.owner, in: graph, newest: newest, compiler: compiler, machine: machine, check: check)
                else { continue }
                result.sha = try head.commit(of: name)
                result.part = "\(platform)-reused"
                if let origin = result.origin { result.detail = "\(result.detail) (reused from \(origin.run) of \(origin.at): nothing it was measured on has changed)" }
                reused.append(result)
            }
            return reused
        }

        func check() async throws(Rule::Rule.Error) -> Swift.String {
            let method = package ? Rule::Rule.Sweep.Method.package : .tests
            let settings =
                package
                ? [platform] + flags
                : Rule.Application.Sweep.Measuring.settings(
                    platform: platform,
                    configuration: configuration,
                    defaults: defaults,
                    untraited: Rule.Application.Sweep.Part.names(untraited)
                )
            guard !commit.isEmpty, commit != Rule.Application.Version.built else { return Rule.Application.Sweep.Measuring.check(method, settings) }
            let end = Swift.ContinuousClock.now.advanced(by: .seconds(600))
            let bare = "\(work)/measuring.git"
            for arguments in [
                ["init", "-q", "--bare", bare],
                ["-C", bare, "fetch", "-q", "--depth", "1", "--filter=blob:none", "https://github.com/\(Rule.organization)/rule", commit],
            ] {
                let ran = try await Rule.Application.Sweep.step(["git"] + arguments, until: end)
                guard ran.code == 0 else { throw .process("rule at \(commit) could not be fetched: \(ran.err)") }
            }
            let tree = try await Rule.Application.Sweep.step(["git", "-C", bare, "ls-tree", "-r", commit, "--", "Sources", "Package.swift"], until: end)
            guard tree.code == 0 else { throw .process("rule's tree could not be read: \(tree.err)") }
            return (settings + [method.version(listing: tree.out)]).joined(separator: " ")
        }
    }
#endif
