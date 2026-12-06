public import Command
import Async_Fanout
import Console
import File_System
import Rule_Composition
public import Rule_Model
import Rule_Repository_Policy
import JSON
import Process

extension Rule.Application.Sweep {
    /// `rule codes sweep graph`: the graph of the fetched fleet.
    public struct Graph: Sendable, Command::Command.`Protocol` {
        public var fleet: Swift.String
        public var heads: Swift.String

        public init(fleet: Swift.String = "fleet", heads: Swift.String = "work/heads.json") {
            self.fleet = fleet
            self.heads = heads
        }
    }
}

extension Rule.Application.Sweep.Graph {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "graph",
            abstract: "Print the graph of the fetched fleet as JSON.",
            discussion: """
                For each checkout in --fleet that has a Package.swift, by name: its commit from --heads, its layer, \
                platforms and Embedded target from its .github/metadata.yaml (no platforms is every platform), its \
                Swift files under Sources and Tests, and the repositories of the fleet its manifests name. The exit \
                status is 0, or 2 when the fleet or the heads could not be read.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(
                \.fleet,
                name: .long(.literal("fleet")),
                placeholder: "directory",
                help: .init(abstract: "The directory of the checkouts (default: fleet).")
            )
            Command::Command.Option(
                \.heads,
                name: .long(.literal("heads")),
                placeholder: "file",
                help: .init(abstract: "The sweep's heads (default: work/heads.json).")
            )
        }
    }

    public mutating func run() async throws(Rule_Model::Rule.Error) {
        do throws(Rule_Model::Rule.Error) {
            let nodes = try await Self.nodes(fleet: fleet, heads: try Rule.Application.Sweep.heads(heads))
            print(JSON.array(nodes.map(\.json)).serialize())
        } catch {
            Console.Output.error("rule codes sweep graph: \(error)\n")
            Process.Exit.normal(2)
        }
    }

    /// The nodes of every checkout in `fleet` that has a `Package.swift`.
    static func nodes(
        fleet: Swift.String,
        heads: [Swift.String: Swift.String]
    ) async throws(Rule_Model::Rule.Error) -> [Rule_Model::Rule.Composition.Plan.Node] {
        var names: [Swift.String] = []
        for name in try Self.entries(of: fleet).sorted()
        where File.System.Stat.exists(at: try Rule.Application.Compose.path("\(fleet)/\(name)/Package.swift")) {
            names.append(name)
        }
        let read: [Swift.Result<Rule_Model::Rule.Composition.Plan.Node, Rule_Model::Rule.Error>] = await Async.Fanout().map(names) { name in
            do throws(Rule_Model::Rule.Error) {
                return .success(
                    try await Rule.Application.Compose.blocking { () throws(Rule_Model::Rule.Error) in
                        try Self.node(name, in: fleet, sha: heads[name] ?? "")
                    }
                )
            } catch {
                return .failure(error)
            }
        }
        var nodes: [Rule_Model::Rule.Composition.Plan.Node] = []
        for result in read {
            switch result {
            case .success(let node): nodes.append(node)
            case .failure(let error): throw error
            }
        }
        let known = Swift.Set(names)
        return nodes.map { node in
            var node = node
            node.dependencies = node.dependencies.filter(known.contains)
            return node
        }
    }

    /// One checkout's node; its dependencies are every repository of the organization its manifests name.
    static func node(_ name: Swift.String, in fleet: Swift.String, sha: Swift.String) throws(Rule_Model::Rule.Error) -> Rule_Model::Rule.Composition.Plan.Node {
        let root = "\(fleet)/\(name)"
        let metadata = Rule_Model::Rule.Repository.Policy.Deviation.read(root: root)
        var named: Swift.Set<Swift.String> = []
        for entry in try entries(of: root) where entry.hasPrefix("Package") && entry.hasSuffix(".swift") {
            let text = try Rule_Model::Rule.Composition.text(at: try Rule.Application.Compose.path("\(root)/\(entry)"))
            named.formUnion(Rule_Model::Rule.Composition.repositories(of: Rule.organization, namedIn: text))
        }
        named.remove(name)
        return .init(
            name: name,
            layer: Rule_Model::Rule.Layer(name: metadata.layer),
            files: try swiftFiles(in: root),
            dependencies: named.sorted(),
            sha: sha,
            platforms: Rule_Model::Rule.Composition.Plan.Node.platforms(metadata.platforms),
            target: metadata.embeddedTarget
        )
    }

    /// The names in a directory.
    static func entries(of directory: Swift.String) throws(Rule_Model::Rule.Error) -> [Swift.String] {
        let path = try Rule.Application.Compose.path(directory)
        do throws(File.Directory.Contents.Error) {
            return try File.Directory.Contents.list(at: File.Directory(path)).map { Swift.String(lossy: $0.name) }
        } catch {
            throw .filesystem("cannot list \(directory): \(error)")
        }
    }

    /// The Swift files under a checkout's `Sources` and `Tests`.
    static func swiftFiles(in root: Swift.String) throws(Rule_Model::Rule.Error) -> Swift.Int {
        var count = 0
        for directory in ["Sources", "Tests"] {
            let path = try Rule.Application.Compose.path("\(root)/\(directory)")
            guard File(path).stat.isDirectory else { continue }
            do throws(File.Directory.Walk.Error) {
                try File.Directory(path).walk.files { file in
                    if "\(file.path)".hasSuffix(".swift") { count += 1 }
                    return .continue
                }
            } catch {
                throw .filesystem("cannot list \(path): \(error)")
            }
        }
        return count
    }
}
