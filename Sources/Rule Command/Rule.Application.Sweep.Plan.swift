#if Command
    package import Command
    import Console
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition

    extension Rule.Application.Sweep {
        package struct Plan: Sendable, Command::Command.`Protocol` {
            package var graph: Swift.String
            package var budget: Swift.Int
            package var most: Swift.Int = 0
            package var platform: Swift.String
            package var only: [Swift.String]
            package var ids: Swift.Bool = false
            package var tested: Swift.String = ""
            package var into: Swift.String = ""
            package var output: Swift.Bool = false
            package var owed: Swift.String = "work/owed.txt"
            package var reused: Swift.String = ""

            package init(graph: Swift.String = "work/graph.json", budget: Swift.Int = 16000, platform: Swift.String = "linux", only: [Swift.String] = []) {
                self.graph = graph
                self.budget = budget
                self.platform = platform
                self.only = only
            }
        }
    }

    extension Rule.Application.Sweep.Plan {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "plan",
                abstract: "Print the parts of a sweep as JSON.",
                discussion: """
                    The parts of the graph --graph holds, as rule codes compose --parts splits them: each part tests \
                    some repositories of one layer group and holds every repository they depend on, within --budget \
                    Swift files. A repository that takes packages from outside the fleet stands in a part with no fork of one of these. A part holds at most --most repositories that it tests. A macOS part tests at most 100 when --most is not given: where a run shared by several repositories fails, each of them is tested again alone, and 100 such runs still end before the part's deadline. Each part's id is <platform>-<number>. --only tests the repositories it names only \
                    (repeat it, or give names separated by spaces); --ids prints only the parts' ids. --tested adds the names a \
                    file holds, as rule codes sweep choose --output writes them; when neither it nor --only names one, \
                    as after a push that moved rule only, there is no part. The repositories --owed names did not run for \
                    lack of time in the last sweep: their parts come first, and they first in their part. --reused adds one part, <platform>-reused, that names the \
                    repositories of those results and that no job runs, so its id is not printed. --into writes the parts to a file, and \
                    --output writes parts=<ids> to GITHUB_OUTPUT, for a workflow's step. The exit status is 0, or 2 when the graph could not be read.
                    """
            )
        }

        static func most(for platform: Swift.String) -> Swift.Int {
            platform.hasPrefix("macos") ? 100 : .max
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.graph,
                    name: .long(.literal("graph")),
                    placeholder: "file",
                    help: .init(abstract: "The graph of the fleet (default: work/graph.json).")
                )
                Command::Command.Option(
                    \.budget,
                    name: .long(.literal("budget")),
                    placeholder: "files",
                    help: .init(abstract: "The Swift files one part may hold, its dependencies included (default: 16000).")
                )
                Command::Command.Option(
                    \.most,
                    name: .long(.literal("most")),
                    placeholder: "repositories",
                    help: .init(abstract: "The repositories one part may test (default: 100 for macos, else no limit).")
                )
                Command::Command.Option(
                    \.platform,
                    name: .long(.literal("platform")),
                    placeholder: "name",
                    help: .init(abstract: "What each part's id starts with (default: linux).")
                )
                Command::Command.Flag(
                    \.ids,
                    name: .long(.literal("ids")),
                    help: .init(abstract: "Print only the ids of the parts, as a JSON array.")
                )
                Command::Command.Option(
                    \.tested,
                    name: .long(.literal("tested")),
                    placeholder: "file",
                    help: .init(abstract: "Test the repositories this file names too; with none named, plan no part.")
                )
                Command::Command.Option(\.owed, name: .long(.literal("owed")), placeholder: "file", help: .init(abstract: "The repositories to test first (default: work/owed.txt, when it is there)."))
                Command::Command.Option(\.reused, name: .long(.literal("reused")), placeholder: "file", help: .init(abstract: "The results that rule codes sweep reuse wrote."))
                Command::Command.Option(\.into, name: .long(.literal("into")), placeholder: "file", help: .init(abstract: "Write the parts to this file."))
                Command::Command.Flag(\.output, name: .long(.literal("output")), help: .init(abstract: "Write parts=<ids> to GITHUB_OUTPUT."))
                Command::Command.Option<Self, Swift.String>.Many(
                    \.only,
                    name: .long(.literal("only")),
                    placeholder: "repository",
                    help: .init(abstract: "Test this repository only, and others named so. Repeat it.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                var names = tested.isEmpty ? try Rule.Application.Sweep.Listing.tested(only, in: Rule.Application.Sweep.Heads.directory(of: graph)) : Rule.Application.Sweep.Part.names(only)
                if !tested.isEmpty {
                    names += try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path(tested))
                        .split(whereSeparator: \.isWhitespace).map(Swift.String.init)
                }
                let plan =
                    !tested.isEmpty && names.isEmpty
                    ? Rule::Rule.Composition.Plan(parts: [])
                    : Rule::Rule.Composition.Plan(
                        nodes: try Rule.Application.Sweep.graph(graph),
                        budget: budget,
                        most: most > 0 ? most : Self.most(for: platform),
                        tested: names.isEmpty ? nil : Swift.Set(names),
                        prefix: platform
                    )
                let parts = Rule::Rule.Composition.Plan.Part.first(try Rule.Application.Sweep.owed(owed), in: plan.parts)
                let identities = JSON.array(parts.map { .string($0.id) }).serialize()
                if !into.isEmpty {
                    let names = reused.isEmpty ? [] : try Rule.Application.Sweep.lines(reused).map { Swift.String($0["name"]) }
                    let still = names.isEmpty ? [] : [Rule::Rule.Composition.Plan.Part(id: "\(platform)-reused", tested: names, members: [], files: 0)]
                    try Rule.Application.Compose.write(Rule::Rule.Composition.Plan(parts: parts + still).json.serialize() + "\n", at: into)
                }
                if output {
                    try Rule.Application.Sweep.output(["parts=\(identities)"])
                }
                if !into.isEmpty || output {
                    for part in parts {
                        print("\(part.id): tests \(part.tested.count), members \(part.members.count), \(part.files) files")
                    }
                } else if ids {
                    print(identities)
                } else {
                    print(Rule::Rule.Composition.Plan(parts: parts).json.serialize())
                    for part in parts {
                        Console.Output.error("\(part.id): tests \(part.tested.count), members \(part.members.count), \(part.files) files\n")
                    }
                }
            } catch {
                Console.Output.error("rule codes sweep plan: \(error)\n")
                Process.Exit.normal(2)
            }
        }
    }
#endif
