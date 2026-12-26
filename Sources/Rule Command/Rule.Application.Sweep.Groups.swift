#if Command
    package import Command
    import Console
    import Git
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition
    import Rule_Sweep
    import Sweep

    extension Rule.Application.Sweep {
        package struct Groups: Sendable, Command::Command.`Protocol` {
            package var graph: Swift.String
            package var budget: Swift.Int
            package var most: Swift.Int
            package var platform: Swift.String
            package var only: [Swift.String]
            package var heads: Swift.String = "work/heads.json"
            package var results: Swift.String = ""
            package var ids: Swift.Bool = false
            package var tested: Swift.String = ""
            package var reused: Swift.String = ""
            package var into: Swift.String = ""
            package var output: Swift.Bool = false
            package var owed: Swift.String = "work/owed.txt"

            package init(
                graph: Swift.String = "work/graph.json",
                budget: Swift.Int = 4000,
                most: Swift.Int = 40,
                platform: Swift.String = "windows",
                only: [Swift.String] = []
            ) {
                self.graph = graph
                self.budget = budget
                self.most = most
                self.platform = platform
                self.only = only
            }
        }
    }

    extension Rule.Application.Sweep.Groups {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "groups",
                abstract: "Print the groups of a daily sweep (Windows or Embedded) as JSON.",
                discussion: """
                    The groups of the graph --graph holds, in which each package is built on its own, from nothing: \
                    as many as their Swift files, each package counted with every repository it depends on, over \
                    --budget, and at most --most. A package whose platforms: names other platforms only is excepted, in \
                    the part "excepted"; on embedded an atom, or a package whose row in rule.codes' inventory (in graph.json) names an Embedded target or embedded among its platforms, is built, and every other package is excepted. --only builds the packages it names only \
                    (repeat it, or give names separated by spaces). --tested adds the names a file holds, as rule codes \
                    sweep choose --output writes them; when neither it nor --only names one, there is no group and no \
                    result. The packages --owed names did not run for lack of time in the last sweep: their groups come first, \
                    and they first in their group. It prints {"parts": [{"id", "tested", "members", "files"}], "excepted": [{"name", \
                    "detail"}]}; --results writes one result line, with the state offplatform, for each excepted package (of several \
                    device platforms joined by commas, for each platform in a folder of its name beside the file); --ids prints only the ids of the groups to build. --into writes the groups to a file in place of printing \
                    them, and --output writes parts=<ids> to GITHUB_OUTPUT, for a workflow's step. The exit status is 0, or 2 when the graph could not be read.
                    """
            )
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
                    help: .init(abstract: "The Swift files one group may build (default: 4000).")
                )
                Command::Command.Option(
                    \.most,
                    name: .long(.literal("most")),
                    placeholder: "count",
                    help: .init(abstract: "The most groups (default: 40).")
                )
                Command::Command.Option(
                    \.platform,
                    name: .long(.literal("platform")),
                    placeholder: "windows|embedded",
                    help: .init(abstract: "The platform of the sweep (default: windows).")
                )
                Command::Command.Option(
                    \.heads,
                    name: .long(.literal("heads")),
                    placeholder: "file",
                    help: .init(abstract: "With --results, the sweep's heads (default: work/heads.json).")
                )
                Command::Command.Flag(
                    \.ids,
                    name: .long(.literal("ids")),
                    help: .init(abstract: "Print only the ids of the groups to build, as a JSON array.")
                )
                Command::Command.Option(
                    \.results,
                    name: .long(.literal("results")),
                    placeholder: "file",
                    help: .init(abstract: "Write one result line for each excepted package into this file.")
                )
                Command::Command.Option(
                    \.tested,
                    name: .long(.literal("tested")),
                    placeholder: "file",
                    help: .init(abstract: "Build the packages this file names too; with none named, plan no group.")
                )
                Command::Command.Option(
                    \.reused,
                    name: .long(.literal("reused")),
                    placeholder: "file",
                    help: .init(abstract: "The results that rule codes sweep reuse wrote; their packages are one part, <platform>-reused, that no job builds.")
                )
                Command::Command.Option(\.owed, name: .long(.literal("owed")), placeholder: "file", help: .init(abstract: "The packages to build first (default: work/owed.txt, when it is there)."))
                Command::Command.Option(\.into, name: .long(.literal("into")), placeholder: "file", help: .init(abstract: "Write the groups to this file."))
                Command::Command.Flag(\.output, name: .long(.literal("output")), help: .init(abstract: "Write parts=<ids> to GITHUB_OUTPUT."))
                Command::Command.Option<Self, Swift.String>.Many(
                    \.only,
                    name: .long(.literal("only")),
                    placeholder: "repository",
                    help: .init(abstract: "Build this package only, and others named so. Repeat it.")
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
                guard tested.isEmpty || !names.isEmpty else {
                    try finish(plan: JSON.object([("parts", .array([]))]), identities: "[]", lines: [])
                    return
                }
                let groups = Rule::Rule.Sweep.Groups(
                    nodes: try Rule.Application.Sweep.graph(graph),
                    platform: platform,
                    budget: budget,
                    most: most,
                    tested: names.isEmpty ? nil : Swift.Set(names)
                )
                let parts = Rule::Rule.Composition.Plan.Part.first(try Rule.Application.Sweep.owed(owed), in: groups.parts)
                let identities = JSON.array(parts.filter { $0.id != "excepted" }.map { .string($0.id) }).serialize()
                if ids {
                    print(identities)
                    return
                }
                var plan = groups.json(parts: parts)
                do {
                    plan = plan.owned(by: try Rule.Application.Sweep.heads(self.heads).mapValues(\.owner))
                } catch {}
                for part in parts {
                    Console.Output.error("\(part.id): builds \(part.tested.count), fetches \(part.members.count), \(part.files) files\n")
                }
                var lines: [Swift.String] = []
                if !results.isEmpty {
                    let heads = try Rule.Application.Sweep.heads(self.heads)
                    let devices = Rule::Rule.Sweep.Device.named(platform)
                    if devices.count > 1 {
                        let place = results.split(separator: "/", omittingEmptySubsequences: false).map(Swift.String.init)
                        for device in devices {
                            let folder = (place.dropLast() + [device.rawValue]).joined(separator: "/")
                            try Rule.Application.Compose.make(folder)
                            let written = Self.lines(groups.excepted, on: device.rawValue, heads: heads).joined()
                            try Rule.Application.Compose.write(written, at: "\(folder)/\(place.last ?? "")")
                        }
                    } else {
                        lines = Self.lines(groups.excepted, on: platform, heads: heads)
                    }
                }
                try finish(plan: plan, identities: identities, lines: lines)
            } catch {
                Console.Output.error("rule codes sweep groups: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        static func lines(
            _ excepted: [Rule::Rule.Sweep.Groups.Exception],
            on platform: Swift.String,
            heads: [Swift.String: Rule.Application.Sweep.Head]
        ) -> [Swift.String] {
            excepted.map { exception in
                Sweep::Sweep.Result(
                    name: exception.name,
                    owner: heads[exception.name]?.owner ?? Rule.organization,
                    sha: heads[exception.name].flatMap { Git.Object.ID(rawValue: $0.sha) },
                    state: .offplatform,
                    detail: exception.detail,
                    part: "excepted",
                    platform: platform
                ).json.serialize() + "\n"
            }
        }

        private func finish(plan: JSON, identities: Swift.String, lines: [Swift.String]) throws(Rule::Rule.Error) {
            var plan = plan
            let names = reused.isEmpty ? [] : try Rule.Application.Sweep.lines(reused).map { $0["name"] }
            if !names.isEmpty {
                let part = JSON.object([("id", .string("\(platform)-reused")), ("tested", .array(names)), ("members", .array([])), ("files", .number(0))])
                plan = .object([("parts", .array((plan["parts"].array ?? []) + [part])), ("excepted", plan["excepted"])])
            }
            if into.isEmpty {
                print(plan.serialize())
            } else {
                try Rule.Application.Compose.write(plan.serialize() + "\n", at: into)
            }
            if !results.isEmpty {
                try Rule.Application.Compose.write(lines.joined(), at: results)
            }
            if output {
                try Rule.Application.Sweep.output(["parts=\(identities)"])
            }
        }
    }
#endif
