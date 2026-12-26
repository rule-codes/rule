#if Command
    package import Command
    import Console
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition

    extension Rule.Application.Sweep {
        package struct Fetch: Sendable, Command::Command.`Protocol` {
            package var names: [Swift.String]
            package var heads: Swift.String
            package var into: Swift.String
            package var graph: Swift.String = ""
            package var inventory: Swift.String = ""
            package var roles: Swift.String = ""

            package init(names: [Swift.String] = [], heads: Swift.String = "work/heads.json", into: Swift.String = "fleet") {
                self.names = names
                self.heads = heads
                self.into = into
            }
        }
    }

    extension Rule.Application.Sweep.Fetch {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "fetch",
                abstract: "Fetch repositories of the organization at the sweep's heads, one commit deep.",
                discussion: """
                    Each repository named, or every repository --heads names when none is, is fetched at the commit \
                    --heads gives it into <into>/<name>, one commit deep, with a branch main at that commit; 16 at a \
                    time, each in four attempts. A checkout already there is kept. --graph then writes the graph of the \
                    fetched fleet to a file, as rule codes sweep graph prints it. --inventory keeps rule.codes' \
                    inventory, read with retries, in a file, and --roles census's roles, so that later jobs read them \
                    from there. With list.json beside --heads (a sweep of a list), a package of the fleet that the \
                    list lacks and one of its packages names is refused, for it would be read at main. The exit status is 0 when every repository was fetched, 1 when one was not (each is \
                    named on standard error), 2 when the heads, the inventory, the roles or the graph could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.heads,
                    name: .long(.literal("heads")),
                    placeholder: "file",
                    help: .init(abstract: "The sweep's heads, [{\"name\", \"sha\", \"owner\"}], owner rule-codes when absent (default: work/heads.json).")
                )
                Command::Command.Option(
                    \.into,
                    name: .long(.literal("into")),
                    placeholder: "directory",
                    help: .init(abstract: "The directory the checkouts go into (default: fleet).")
                )
                Command::Command.Option(\.graph, name: .long(.literal("graph")), placeholder: "file", help: .init(abstract: "Write the graph of the fetched fleet to this file."))
                Command::Command.Option(\.inventory, name: .long(.literal("inventory")), placeholder: "file", help: .init(abstract: "Keep rule.codes' inventory in this file."))
                Command::Command.Option(\.roles, name: .long(.literal("roles")), placeholder: "file", help: .init(abstract: "Keep census's roles in this file."))
                Command::Command.Positional<Self, Swift.String>.Many(
                    \.names,
                    name: "names",
                    placeholder: "repository",
                    arity: .atLeast(0),
                    help: .init(abstract: "A repository to fetch; none is every repository of the heads.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let code: Swift.Int32
            do throws(Rule::Rule.Error) {
                let heads = try Rule.Application.Sweep.heads(self.heads)
                try Rule.Application.Compose.make(into)
                let names = names.isEmpty ? heads.keys.sorted() : names
                let failed = await Rule.Application.Sweep.fetch(names, heads: heads, into: into)
                for failure in failed { Console.Output.error("\(failure.name): \(failure.error)\n") }
                print("fetched \(names.count - failed.count) of \(names.count) repositories")
                if failed.isEmpty { try await keep(heads: heads) }
                code = failed.isEmpty ? 0 : 1
            } catch {
                Console.Output.error("rule codes sweep fetch: \(error)\n")
                code = 2
            }
            Process.Exit.normal(code)
        }

        private func keep(heads: [Swift.String: Rule.Application.Sweep.Head]) async throws(Rule::Rule.Error) {
            var inventoryText: Swift.String? = nil
            if !inventory.isEmpty || !graph.isEmpty {
                let text = try await Rule::Rule.Inventory.text("")
                if !inventory.isEmpty { try Rule.Application.Compose.write(text, at: inventory) }
                inventoryText = text
            }
            if !roles.isEmpty {
                try Rule.Application.Compose.write(try await Rule::Rule.Roles.text(""), at: roles)
            }
            guard !graph.isEmpty, let inventoryText else { return }
            let nodes = try await Rule.Application.Sweep.Graph.nodes(
                fleet: into,
                heads: heads,
                inventory: try Rule::Rule.Inventory(Swift.Array(inventoryText.utf8))
            )
            if let strangers = try Rule.Application.Sweep.Listing(in: Rule.Application.Sweep.Heads.directory(of: self.heads))?.strangers(among: nodes), !strangers.isEmpty {
                throw .configuration("the list does not hold every package of the fleet that its packages take: \(strangers.joined(separator: "; "))")
            }
            try Rule.Application.Compose.write(JSON.array(nodes.map(\.json)).serialize() + "\n", at: graph)
            print("graph of \(nodes.count) repositories")
        }
    }
#endif
