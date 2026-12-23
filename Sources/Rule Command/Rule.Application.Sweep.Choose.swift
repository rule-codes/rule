#if Command
    package import Command
    import Console
    import File_System
    import JSON
    import Process
    package import Rule
    import Rule_Composition
    import Rule_Sweep

    extension Rule.Application.Sweep {
        package struct Choose: Sendable, Command::Command.`Protocol` {
            package var work: Swift.String
            package var lintID: Swift.String
            package var only: [Swift.String]
            package var relint: Swift.Bool
            package var unlinted: Swift.Bool
            package var checks: Swift.Bool
            package var hops: Swift.Bool
            package var hidden: Swift.Bool
            package var narrow: Swift.Bool
            package var toolchain: Swift.String
            package var output: Swift.Bool

            package init(
                work: Swift.String = "work",
                lintID: Swift.String = "",
                only: [Swift.String] = [],
                relint: Swift.Bool = false,
                unlinted: Swift.Bool = false,
                checks: Swift.Bool = false,
                hops: Swift.Bool = false,
                hidden: Swift.Bool = false,
                narrow: Swift.Bool = false,
                toolchain: Swift.String = "",
                output: Swift.Bool = false
            ) {
                self.work = work
                self.lintID = lintID
                self.only = only
                self.relint = relint
                self.unlinted = unlinted
                self.checks = checks
                self.hops = hops
                self.hidden = hidden
                self.narrow = narrow
                self.toolchain = toolchain
                self.output = output
            }
        }
    }

    extension Rule.Application.Sweep.Choose {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "choose",
                abstract: "Say whether a head moved since the last sweep, and write the shards of the lint it owes.",
                discussion: """
                    The work directory holds heads.json and last.json, the platform's state after the last sweep (an \
                    empty or missing file is no state); graph.json, when it is there, orders and bounds the repositories \
                    to lint. A lint is owed for a repository whose head, or --lint-id (the id of rule's lint rules, from \
                    rule codes sweep lint-id), is not what its last lint read: two commits of rule that lint alike have \
                    the same id, and a state that holds no id owes every lint once. --relint owes every \
                    repository, --only those it names (repeat it), --without-lint none. It writes <work>/lint.json ({"shards": [[names]]}) and prints five lines for a workflow's \
                    outputs: moved=true|false, owed=<count>, started=<when the last sweep started>, record=<its record> and \
                    shards=[1, …]. With --checks it also writes <work>/checks.json, the shards of the two checks \
                    (allocations and validate) of every repository or of those --only names, and prints checks=[1, …]. \
                    With --hops it also writes <work>/hops.json, the shards of the hop counts owed and the key of each \
                    ({"shards": [[names]], "keys": {name: key}}), and prints hops=[1, …]: a count is owed for a \
                    repository whose head, a dependency's head or --toolchain is not what its last count read, which \
                    the state keeps under hops; with --only, for those it names. With --hidden it writes \
                    <work>/hidden.json and prints hidden=[1, …] the same way, for the hidden-dependency counts, whose \
                    keys the state keeps under hidden. With --narrow it prints \
                    narrow=true|false and tested=<names, separated by spaces>: the repositories whose head moved since \
                    the last sweep and every repository that depends on them, directly or not, from graph.json, and those \
                    <work>/owed.txt names; \
                    narrow=false (no state, or no graph) tests the whole fleet. The checks then shard those only. Without \
                    --lint-id it reads the id from <work>/lintid; --only also takes names separated by spaces. With \
                    --output it writes shards, checks, hops, hidden (each [] when not asked) and narrow to \
                    GITHUB_OUTPUT, and the names tested to <work>/tested.txt, for a workflow's step. The exit status is 0, or 2 when the work directory could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The sweep's work directory (default: work)."))
                Command::Command.Option(\.lintID, name: .long(.literal("lint-id")), placeholder: "id", help: .init(abstract: "The id of the lint rules the lint runs."))
                Command::Command.Option<Self, Swift.String>.Many(
                    \.only,
                    name: .long(.literal("only")),
                    placeholder: "repository",
                    help: .init(abstract: "Lint this repository only, and others named so. Repeat it.")
                )
                Command::Command.Flag(\.relint, name: .long(.literal("relint")), help: .init(abstract: "Lint every repository, also one whose head was linted."))
                Command::Command.Flag(\.unlinted, name: .long(.literal("without-lint")), help: .init(abstract: "Owe no lint."))
                Command::Command.Flag(\.checks, name: .long(.literal("checks")), help: .init(abstract: "Write the shards of the two checks, allocations and validate."))
                Command::Command.Flag(\.hops, name: .long(.literal("hops")), help: .init(abstract: "Write the shards of the hop counts owed."))
                Command::Command.Flag(\.hidden, name: .long(.literal("hidden")), help: .init(abstract: "Write the shards of the hidden-dependency counts owed."))
                Command::Command.Flag(\.narrow, name: .long(.literal("narrow")), help: .init(abstract: "Print the repositories a sweep after a push tests: the moved ones and their dependents."))
                Command::Command.Option(\.toolchain, name: .long(.literal("toolchain")), placeholder: "name", help: .init(abstract: "The toolchain the hop and hidden-dependency counts build with."))
                Command::Command.Flag(\.output, name: .long(.literal("output")), help: .init(abstract: "Write the step's outputs to GITHUB_OUTPUT and the names tested to <work>/tested.txt."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                let lintIDFile = try Rule.Application.Compose.path("\(work)/lintid")
                if lintID.isEmpty, !unlinted, File.System.Stat.exists(at: lintIDFile) {
                    lintID = Swift.String(try Rule::Rule.Composition.text(at: lintIDFile).filter { !$0.isWhitespace })
                }
                guard unlinted || !lintID.isEmpty else { throw .configuration("--lint-id is not given") }
                let only = self.only.flatMap { $0.split(whereSeparator: \.isWhitespace).map(Swift.String.init) }
                var lines: [Swift.String] = []
                let heads = try Rule.Application.Sweep.heads("\(work)/heads.json").mapValues(\.sha)
                var state: JSON = .null
                do { state = try Rule.Application.Sweep.read("\(work)/last.json") } catch {}
                let graph = "\(work)/graph.json"
                let nodes =
                    File.System.Stat.exists(at: try Rule.Application.Compose.path(graph))
                    ? try Rule.Application.Sweep.graph(graph)
                    : []
                let names = nodes.isEmpty ? heads.keys.sorted() : nodes.map(\.name)
                let choice = Rule::Rule.Sweep.Choice(
                    heads: heads,
                    names: unlinted ? [] : names,
                    state: state,
                    identity: lintID,
                    only: only,
                    relint: relint
                )
                try Rule.Application.Compose.write(choice.json.serialize() + "\n", at: "\(work)/lint.json")
                lines.append("moved=\(choice.moved)")
                lines.append("owed=\(choice.owed.count)")
                lines.append("started=\(Swift.String(state["started"]))")
                lines.append("record=\(Swift.String(state["record"]))")
                lines.append("shards=[\(choice.shards.indices.map { "\($0 + 1)" }.joined(separator: ","))]")
                let dependencies = Swift.Dictionary(nodes.map { ($0.name, $0.dependencies) }, uniquingKeysWith: { first, _ in first })
                let tested =
                    narrow && !nodes.isEmpty
                    ? Rule::Rule.Sweep.Choice.Tested(heads: heads, names: names, dependencies: dependencies, state: state, owed: try Rule.Application.Sweep.owed("\(work)/owed.txt")).names
                    : nil
                if narrow {
                    lines.append("narrow=\(tested != nil)")
                    lines.append("tested=\((tested ?? []).joined(separator: " "))")
                }
                if checks {
                    let shards = Rule::Rule.Sweep.Choice.shards(names.filter { (only.isEmpty || only.contains($0)) && (tested?.contains($0) ?? true) })
                    let json = JSON.object([("shards", .array(shards.map { .array($0.map(JSON.string)) }))])
                    try Rule.Application.Compose.write(json.serialize() + "\n", at: "\(work)/checks.json")
                    lines.append("checks=[\(shards.indices.map { "\($0 + 1)" }.joined(separator: ","))]")
                }
                for kind in [hops ? "hops" : nil, hidden ? "hidden" : nil].compactMap({ $0 }) {
                    let owed = Rule::Rule.Sweep.Choice.Count(
                        heads: heads,
                        names: names,
                        dependencies: dependencies,
                        state: state,
                        toolchain: toolchain,
                        only: only,
                        under: kind
                    )
                    try Rule.Application.Compose.write(owed.json.serialize() + "\n", at: "\(work)/\(kind).json")
                    let count = Rule::Rule.Sweep.Choice.shards(owed.owed).count
                    lines.append("\(kind)=[\((0..<count).map { "\($0 + 1)" }.joined(separator: ","))]")
                }
                for line in lines { print(line) }
                if output {
                    try write(lines)
                }
            } catch {
                Console.Output.error("rule codes sweep choose: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        private func write(_ lines: [Swift.String]) throws(Rule::Rule.Error) {
            func value(_ key: Swift.String) -> Swift.String? {
                lines.first { $0.hasPrefix(key + "=") }.map { Swift.String($0.dropFirst(key.count + 1)) }
            }
            var outputs: [Swift.String] = []
            for key in ["shards", "checks", "hops", "hidden"] {
                outputs.append("\(key)=\(value(key) ?? "[]")")
            }
            let narrow = value("narrow") ?? "false"
            outputs.append("narrow=\(narrow)")
            let tested = value("tested") ?? ""
            try Rule.Application.Compose.write(tested + "\n", at: "\(work)/tested.txt")
            print("\(value("owed") ?? "0") repositories to lint")
            if narrow == "true" {
                print("Narrow: tests \(tested.split(separator: " ").count) repositories: \(tested)")
            }
            try Rule.Application.Sweep.output(outputs)
        }
    }
#endif
