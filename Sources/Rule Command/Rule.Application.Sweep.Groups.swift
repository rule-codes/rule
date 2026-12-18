package import Command
import Console
import JSON
import Process
package import Rule
import Rule_Composition
import Rule_Sweep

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
                (repeat it). It prints {"parts": [{"id", "tested", "members", "files"}], "excepted": [{"name", \
                "detail"}]}; --results writes one result line, with the state offplatform, for each excepted package; --ids prints only the ids of the groups to build. The exit status is 0, or 2 when the graph could not be read.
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
            let groups = Rule::Rule.Sweep.Groups(
                nodes: try Rule.Application.Sweep.graph(graph),
                platform: platform,
                budget: budget,
                most: most,
                tested: only.isEmpty ? nil : Swift.Set(only)
            )
            if ids {
                print(JSON.array(groups.parts.filter { $0.id != "excepted" }.map { .string($0.id) }).serialize())
                return
            }
            var plan = groups.json
            if let known = try? Rule.Application.Sweep.heads(self.heads) {
                plan = plan.withOwners(known.mapValues(\.owner))
            }
            print(plan.serialize())
            for part in groups.parts {
                Console.Output.error("\(part.id): builds \(part.tested.count), fetches \(part.members.count), \(part.files) files\n")
            }
            if !results.isEmpty {
                let heads = try Rule.Application.Sweep.heads(self.heads)
                let lines = groups.excepted.map { exception in
                    JSON.object([
                        ("name", .string(exception.name)),
                        ("sha", .string(heads[exception.name]?.sha ?? "")),
                        ("state", .string("offplatform")),
                        ("detail", .string(exception.detail)),
                        ("part", .string("excepted")),
                        ("platform", .string(platform)),
                        ("owner", .string(heads[exception.name]?.owner ?? Rule.organization)),
                        ("tests", .null),
                    ]).serialize() + "\n"
                }
                try Rule.Application.Compose.write(lines.joined(), at: results)
            }
        } catch {
            Console.Output.error("rule codes sweep groups: \(error)\n")
            Process.Exit.normal(2)
        }
    }
}
