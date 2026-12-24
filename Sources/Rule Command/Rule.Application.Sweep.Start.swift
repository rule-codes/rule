#if Command
    package import Command
    import Console
    import File_System
    import JSON
    import Process
    package import Rule

    extension Rule.Application.Sweep {
        package struct Start: Sendable, Command::Command.`Protocol` {
            package var repository: Swift.String
            package var ref: Swift.String
            package var workflows: Swift.String
            package var moved: Swift.String
            package var pins: Swift.String
            package var server: Swift.String

            package init(
                repository: Swift.String = "rule-codes/.github",
                ref: Swift.String = "main",
                workflows: Swift.String = "",
                moved: Swift.String = "[]",
                pins: Swift.String = "",
                server: Swift.String = ""
            ) {
                self.repository = repository
                self.ref = ref
                self.workflows = workflows
                self.moved = moved
                self.pins = pins
                self.server = server
            }
        }
    }

    extension Rule.Application.Sweep.Start {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "start",
                abstract: "Start the sweeps whose earlier run has completed, with census=true.",
                discussion: """
                    Each workflow of --workflows (names without .yml, separated by spaces) whose earlier run in \
                    --repository is requested, queued, pending, waiting or in progress is not started: its first job \
                    would end it at once. A run of named repositories counts for neither. --server names a workflow that starts only when a repository of --moved \
                    (a JSON array of owner/name) is a pin of --pins (a Package.resolved) or is rule-codes/.github; when \
                    the pins cannot be read, it starts. It reads and starts through gh, with GH_TOKEN. The exit status is \
                    0 when every start was made, 2 when one could not be made.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.repository,
                    name: .long(.literal("repository")),
                    placeholder: "owner/name",
                    help: .init(abstract: "The repository of the workflows (default: rule-codes/.github).")
                )
                Command::Command.Option(\.ref, name: .long(.literal("ref")), placeholder: "branch", help: .init(abstract: "The branch the workflows run on (default: main)."))
                Command::Command.Option(\.workflows, name: .long(.literal("workflows")), placeholder: "name ...", help: .init(abstract: "The sweeps, separated by spaces."))
                Command::Command.Option(\.moved, name: .long(.literal("moved")), placeholder: "json", help: .init(abstract: "The repositories that moved, as a JSON array of owner/name."))
                Command::Command.Option(\.pins, name: .long(.literal("pins")), placeholder: "file", help: .init(abstract: "The Package.resolved of the server."))
                Command::Command.Option(\.server, name: .long(.literal("server")), placeholder: "name", help: .init(abstract: "The workflow that starts only when the server's graph moved."))
            }
        }

        package static let states: [Swift.String] = ["requested", "queued", "pending", "waiting", "in_progress"]

        package mutating func run() async throws(Rule::Rule.Error) {
            var start: [Swift.String] = []
            for workflow in workflows.split(separator: " ").map(Swift.String.init) {
                if let run = await going(workflow) {
                    print("\(workflow) is still going (\(run)): not started")
                } else {
                    start.append(workflow)
                }
            }
            if !server.isEmpty {
                let names = Self.names(moved)
                switch Self.pinned(pins) {
                case nil:
                    print("\(server): the server's pins could not be read; started")
                    start.append(server)

                case let locations?:
                    let hit = Self.hit(moved: names, pins: locations)
                    if hit.isEmpty {
                        print("\(server): no moved repository is in the server's graph: not started")
                    } else {
                        print("\(server): the server's graph moved: \(hit.joined(separator: " "))")
                        start.append(server)
                    }
                }
            }
            var failed = false
            for workflow in start {
                let answer = await Rule.Application.Sweep.Claim.gh([
                    "api", "-X", "POST", "repos/\(repository)/actions/workflows/\(workflow).yml/dispatches",
                    "-f", "ref=\(ref)", "-f", "inputs[census]=true",
                ])
                if answer.code == 0 {
                    print("started \(workflow)")
                } else {
                    Console.Output.error("rule codes sweep start: \(workflow) could not be started\n")
                    failed = true
                }
            }
            if failed { Process.Exit.normal(2) }
        }

        func going(_ workflow: Swift.String) async -> Swift.String? {
            for state in Self.states {
                let answer = await Rule.Application.Sweep.Claim.gh([
                    "api", "repos/\(repository)/actions/workflows/\(workflow).yml/runs?status=\(state)&per_page=100",
                ])
                guard answer.code == 0, let run = Self.parsed(answer.out).flatMap({ Rule.Application.Sweep.Going.earlier($0).first }) else { continue }
                return run
            }
            return nil
        }

        static func parsed(_ text: Swift.String) -> JSON? {
            do throws(JSON.Error) {
                return try JSON.parse(text)
            } catch {
                return nil
            }
        }

        static func names(_ text: Swift.String) -> [Swift.String] {
            (parsed(text)?.array ?? []).map { Swift.String($0) }
        }

        static func pinned(_ file: Swift.String) -> [Swift.String]? {
            guard !file.isEmpty else { return nil }
            let resolved: JSON
            do throws(Rule::Rule.Error) {
                resolved = try Rule.Application.Sweep.read(file)
            } catch {
                return nil
            }
            return resolved["pins"].array.map { pins in pins.map { Self.normal(Swift.String($0["location"])) } }
        }

        static func normal(_ location: Swift.String) -> Swift.String {
            var name = location.lowercased()
            if name.hasPrefix("https://github.com/") { name.removeFirst("https://github.com/".count) }
            if name.hasSuffix(".git") { name.removeLast(".git".count) }
            return name
        }

        static func hit(moved: [Swift.String], pins: [Swift.String]) -> [Swift.String] {
            let pinned = Swift.Set(pins)
            return moved.map { $0.lowercased() }.filter { $0 == "rule-codes/.github" || pinned.contains($0) }
        }
    }
#endif
