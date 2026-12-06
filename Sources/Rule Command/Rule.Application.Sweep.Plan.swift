public import Command
import Console
import Rule_Composition
public import Rule_Model
import JSON
import Process

extension Rule.Application.Sweep {
    /// `rule codes sweep plan`: the parts of a sweep, from its graph.
    public struct Plan: Sendable, Command::Command.`Protocol` {
        public var graph: Swift.String
        public var budget: Swift.Int
        public var platform: Swift.String
        public var only: [Swift.String]
        public var ids: Swift.Bool = false

        public init(graph: Swift.String = "work/graph.json", budget: Swift.Int = 16000, platform: Swift.String = "linux", only: [Swift.String] = []) {
            self.graph = graph
            self.budget = budget
            self.platform = platform
            self.only = only
        }
    }
}

extension Rule.Application.Sweep.Plan {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "plan",
            abstract: "Print the parts of a sweep as JSON.",
            discussion: """
                The parts of the graph --graph holds, as rule codes compose --parts splits them: each part tests \
                some repositories of one layer group and holds every repository they depend on, within --budget \
                Swift files. Each part's id is <platform>-<number>. --only tests the repositories it names only \
                (repeat it); --ids prints only the parts' ids. The exit status is 0, or 2 when the graph could not be read.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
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
            Command::Command.Option<Self, Swift.String>.Many(
                \.only,
                name: .long(.literal("only")),
                placeholder: "repository",
                help: .init(abstract: "Test this repository only, and others named so. Repeat it.")
            )
        }
    }

    public mutating func run() async throws(Rule_Model::Rule.Error) {
        do throws(Rule_Model::Rule.Error) {
            let plan = Rule_Model::Rule.Composition.Plan(
                nodes: try Rule.Application.Sweep.graph(graph),
                budget: budget,
                tested: only.isEmpty ? nil : Swift.Set(only),
                prefix: platform
            )
            if ids {
                print(JSON.array(plan.parts.map { .string($0.id) }).serialize())
            } else {
                print(plan.json.serialize())
                for part in plan.parts {
                    Console.Output.error("\(part.id): tests \(part.tested.count), members \(part.members.count), \(part.files) files\n")
                }
            }
        } catch {
            Console.Output.error("rule codes sweep plan: \(error)\n")
            Process.Exit.normal(2)
        }
    }
}
