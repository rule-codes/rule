#if Command
    package import Command
    import Console
    import File_System
    package import JSON
    import Process
    package import Rule
    import Rule_Composition

    extension Rule.Application.Sweep {
        package struct Going: Sendable, Command::Command.`Protocol` {
            package var repository: Swift.String
            package var workflow: Swift.String
            package var before: Swift.Int
            package var census: Swift.String
            package var output: Swift.String

            package init(
                repository: Swift.String = "rule-codes/.github",
                workflow: Swift.String = "",
                before: Swift.Int = 0,
                census: Swift.String = "",
                output: Swift.String = ""
            ) {
                self.repository = repository
                self.workflow = workflow
                self.before = before
                self.census = census
                self.output = output
            }
        }
    }

    extension Rule.Application.Sweep.Going {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "going",
                abstract: "Say whether a sweep that census's run started goes on: only when no earlier run of it is still going.",
                discussion: """
                    When --census is true, it asks GitHub for the runs of --workflow in --repository that are \
                    requested, queued, pending, waiting or in progress, and names those with an id below --before. A \
                    run whose title ends in "of named repositories" measures those alone and holds up no sweep. \
                    The sweep goes on when there is none; a sweep started without --census true always goes on. It \
                    adds the line start=true or start=false to --output (GitHub's step outputs), or prints it without \
                    --output. A state whose runs cannot be read holds no run. It reads through gh, with GH_TOKEN. The \
                    exit status is 0 when the line is written, 2 when it could not be written.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.repository,
                    name: .long(.literal("repository")),
                    placeholder: "owner/name",
                    help: .init(abstract: "The repository of the workflow (default: rule-codes/.github).")
                )
                Command::Command.Option(\.workflow, name: .long(.literal("workflow")), placeholder: "name", help: .init(abstract: "The sweep's workflow, without .yml."))
                Command::Command.Option(\.before, name: .long(.literal("before")), placeholder: "id", help: .init(abstract: "The id of this run: only runs below it count."))
                Command::Command.Option(\.census, name: .long(.literal("census")), placeholder: "true|false", help: .init(abstract: "Whether census's run started the sweep."))
                Command::Command.Option(\.output, name: .long(.literal("output")), placeholder: "file", help: .init(abstract: "A file of step outputs to add start to."))
            }
        }

        package static let named = " of named repositories"

        package static func earlier(_ answer: JSON, before: Swift.Int = .max) -> [Swift.String] {
            (answer["workflow_runs"].array ?? []).compactMap { run in
                guard let id = Swift.Int(run["id"]), id < before else { return nil }
                guard !Swift.String(run["display_title"]).hasSuffix(named) else { return nil }
                return Swift.String(run["html_url"])
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                var going: [Swift.String] = []
                if census == "true" {
                    for state in Rule.Application.Sweep.Start.states {
                        let answer = await Rule.Application.Sweep.Claim.gh([
                            "api", "repos/\(repository)/actions/workflows/\(workflow).yml/runs?status=\(state)&per_page=100",
                        ])
                        guard answer.code == 0, let parsed = Rule.Application.Sweep.Start.parsed(answer.out) else { continue }
                        for url in Self.earlier(parsed, before: before) where !going.contains(url) { going.append(url) }
                    }
                }
                if !going.isEmpty {
                    print("An earlier \(workflow) is still going: \(going.joined(separator: " ")). The next run of census that reads a moved head starts this sweep again.")
                }
                let line = "start=\(going.isEmpty)\n"
                guard !output.isEmpty else {
                    print(line, terminator: "")
                    return
                }
                let path = try Rule.Application.Compose.path(output)
                let earlier = File.System.Stat.exists(at: path) ? try Rule::Rule.Composition.text(at: path) : ""
                try Rule.Application.Compose.write(earlier + line, at: output)
            } catch {
                Console.Output.error("rule codes sweep going: \(error)\n")
                Process.Exit.normal(2)
            }
        }
    }
#endif
