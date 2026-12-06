public import Command
import Console
import Rule_Composition
public import Rule_Model
import Rule_Sweep
import JSON
import Process

extension Rule.Application.Sweep {
    /// `rule codes sweep groups`: the groups of a daily sweep, from its graph.
    public struct Groups: Sendable, Command::Command.`Protocol` {
        public var graph: Swift.String
        public var budget: Swift.Int
        public var most: Swift.Int
        public var platform: Swift.String
        public var only: [Swift.String]

        public init(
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
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "groups",
            abstract: "Print the groups of a daily sweep (Windows or Embedded) as JSON.",
            discussion: """
                The groups of the graph --graph holds, in which each package is built on its own, from nothing: \
                as many as their Swift files, each package counted with every repository it depends on, over \
                --budget, and at most --most. A package whose platforms: names other platforms only is excepted, in \
                the part "excepted"; on embedded only the atoms are built. --only builds the packages it names only \
                (repeat it). It prints {"parts": [{"id", "tested", "members", "files"}], "excepted": [{"name", \
                "detail"}]}. The exit status is 0, or 2 when the graph could not be read.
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
            Command::Command.Option<Self, Swift.String>.Many(
                \.only,
                name: .long(.literal("only")),
                placeholder: "repository",
                help: .init(abstract: "Build this package only, and others named so. Repeat it.")
            )
        }
    }

    public mutating func run() async throws(Rule_Model::Rule.Error) {
        do throws(Rule_Model::Rule.Error) {
            let groups = Rule_Model::Rule.Sweep.Groups(
                nodes: try Rule.Application.Sweep.graph(graph),
                platform: platform,
                budget: budget,
                most: most,
                tested: only.isEmpty ? nil : Swift.Set(only)
            )
            print(groups.json.serialize())
        } catch {
            Console.Output.error("rule codes sweep groups: \(error)\n")
            Process.Exit.normal(2)
        }
    }
}
