#if Command
    import Async_Fanout
    package import Command
    import Console
    import File_System
    import Git
    import Git_Client
    import JSON
    import Process
    package import Rule
    import Rule_Composition
    import Sweep

    extension Rule.Application.Sweep {
        package struct Graph: Sendable, Command::Command.`Protocol` {
            package var fleet: Swift.String
            package var heads: Swift.String
            package var inventory: Swift.String

            package init(fleet: Swift.String = "fleet", heads: Swift.String = "work/heads.json", inventory: Swift.String = "") {
                self.fleet = fleet
                self.heads = heads
                self.inventory = inventory
            }
        }
    }

    extension Rule.Application.Sweep.Graph {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "graph",
                abstract: "Print the graph of the fetched fleet as JSON.",
                discussion: """
                    For each checkout in --fleet that has a Package.swift, by name: its commit from --heads, its class, \
                    platforms and Embedded target from its row in rule.codes' inventory (no platforms is every \
                    platform; the inventory is fetched from rule.codes, or read from --inventory), its Swift files under \
                    Sources and Tests, and the repositories of the fleet its manifests name. The exit status is 0, or 2 \
                    when the fleet, the heads or the inventory could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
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
                Command::Command.Option(
                    \.inventory,
                    name: .long(.literal("inventory")),
                    placeholder: "file",
                    help: .init(abstract: Rule::Rule.Inventory.help)
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                let nodes = try await Self.nodes(
                    fleet: fleet,
                    heads: try Rule.Application.Sweep.heads(heads),
                    inventory: try await Rule::Rule.Inventory.obtain(inventory)
                )
                print(JSON.array(nodes.map(\.json)).serialize())
            } catch {
                Console.Output.error("rule codes sweep graph: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        static func nodes(
            fleet: Swift.String,
            heads: [Swift.String: Rule.Application.Sweep.Head],
            inventory: Rule::Rule.Inventory
        ) async throws(Rule::Rule.Error) -> [Rule::Rule.Composition.Plan.Node] {
            var names: [Swift.String] = []
            for name in try Self.entries(of: fleet).sorted()
            where File.System.Stat.exists(at: try Rule.Application.Compose.path("\(fleet)/\(name)/Package.swift")) {
                names.append(name)
            }
            let organizations = Rule.organizations + Swift.Set(heads.values.map(\.owner)).subtracting(Rule.organizations).sorted()
            let read: [Swift.Result<Rule::Rule.Composition.Plan.Node, Rule::Rule.Error>] = await Async.Fanout().map(names) { name in
                do throws(Rule::Rule.Error) {
                    return .success(
                        try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                            try Self.node(
                                name,
                                in: fleet,
                                organizations: organizations,
                                sha: heads[name]?.sha ?? "",
                                row: inventory["\(heads[name]?.owner ?? Rule.organization)/\(name)"]
                            )
                        }
                    )
                } catch {
                    return .failure(error)
                }
            }
            var nodes: [Rule::Rule.Composition.Plan.Node] = []
            for result in read {
                switch result {
                case .success(let node): nodes.append(node)
                case .failure(let error): throw error
                }
            }
            let known = Swift.Set(names)
            return nodes.map { node in
                let among = Sweep::Sweep.Node(content: node.content, dependencies: node.dependencies, nested: node.nested, outside: node.outside)
                    .among(known, organizations: organizations)
                var node = node
                node.dependencies = among.dependencies
                node.nested = among.nested
                node.outside = among.outside
                return node
            }
        }

        static func node(
            _ name: Swift.String,
            in fleet: Swift.String,
            organizations: [Swift.String] = Rule.organizations,
            sha: Swift.String,
            row: Rule::Rule.Inventory.Row?
        ) throws(Rule::Rule.Error) -> Rule::Rule.Composition.Plan.Node {
            let root = "\(fleet)/\(name)"
            var manifests: [Swift.String] = []
            for entry in try entries(of: root) where entry.hasPrefix("Package") && entry.hasSuffix(".swift") {
                manifests.append(try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(root)/\(entry)")))
            }
            var tested: Swift.String?
            let tests = try Rule.Application.Compose.path("\(root)/Tests/Package.swift")
            if File.System.Stat.exists(at: tests) {
                tested = try Rule::Rule.Composition.text(at: tests)
            }
            let derived = Sweep::Sweep.Node(
                name: name,
                content: try content(of: sha, in: root),
                manifests: .init(root: manifests, tests: tested),
                organizations: organizations
            )
            return .init(
                name: name,
                kind: row?.kind.flatMap(Rule::Rule.Kind.init(name:)),
                files: try swiftFiles(in: root),
                dependencies: derived.dependencies,
                sha: sha,
                platforms: row?.platforms ?? [],
                target: row?.embeddedTarget ?? "",
                content: derived.content,
                nested: derived.nested,
                outside: derived.outside
            )
        }

        static func content(of sha: Swift.String, in root: Swift.String) throws(Rule::Rule.Error) -> Swift.String {
            guard let commit = Git.Object.ID(rawValue: sha) else { return sha }
            let path = try Rule.Application.Compose.path(root)
            do throws(Git.Client.Error) {
                return try Git.Client().tree(of: commit, at: path).description
            } catch {
                throw .repository("cannot read the content of \(root) at \(sha): \(error)")
            }
        }

        static func entries(of directory: Swift.String) throws(Rule::Rule.Error) -> [Swift.String] {
            let path = try Rule.Application.Compose.path(directory)
            do throws(File.Directory.Contents.Error) {
                return try File.Directory.Contents.list(at: File.Directory(path)).map { Swift.String(lossy: $0.name) }
            } catch {
                throw .filesystem("cannot list \(directory): \(error)")
            }
        }

        static func swiftFiles(in root: Swift.String) throws(Rule::Rule.Error) -> Swift.Int {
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
#endif
