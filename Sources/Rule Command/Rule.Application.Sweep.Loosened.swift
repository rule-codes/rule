#if Command
    package import Command
    import Console
    package import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Sweep
    import Sweep

    extension Rule.Application.Sweep {
        package struct Loosened: Sendable, Command::Command.`Protocol` {
            package var work: Swift.String
            package var fleet: Swift.String

            package init(work: Swift.String = "work", fleet: Swift.String = "fleet") {
                self.work = work
                self.fleet = fleet
            }
        }
    }

    extension Rule.Application.Sweep.Loosened {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "loosened",
                abstract: "Name the test expectations that the commits since the last sweep removed or loosened, in each repository that moved.",
                discussion: """
                    The work directory holds heads.json and last.json, the state of the last sweep ({"heads": {name: \
                    commit}}). A repository moved when last.json holds a head for it and that head differs; a \
                    repository with no earlier head is not read. Each moved repository is fetched into --fleet, and its \
                    commits after the earlier head up to its head are read as `rule codes sweep expectations` reads \
                    them; an expectation that another moved repository gained has moved, and is no finding. Each \
                    finding is written as one line of JSON, with name and owner first, to \
                    <work>/expectations-<name>.jsonl. The exit status is 0 when the lines are written, also when some \
                    repositories could not be read (they are counted), and 2 when the work directory could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The sweep's work directory (default: work)."))
                Command::Command.Option(\.fleet, name: .long(.literal("fleet")), placeholder: "directory", help: .init(abstract: "Where the moved repositories are fetched (default: fleet)."))
            }
        }

        package static func moves(heads: JSON, last: JSON) -> [Move] {
            (heads.array ?? []).compactMap { head in
                let name = Swift.String(head["name"])
                let sha = Swift.String(head["sha"])
                let was = Swift.String(last["heads"][name])
                guard !was.isEmpty, was != sha else { return nil }
                let owner = Swift.String(head["owner"])
                return Move(name: name, owner: owner.isEmpty ? Rule.organization : owner, was: was, sha: sha)
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                let heads = try Rule.Application.Sweep.read("\(work)/heads.json")
                let moves = Self.moves(heads: heads, last: try Rule.Application.Sweep.read("\(work)/last.json"))
                print("\(moves.count) repositories moved since the last sweep")
                var failed = 0
                var readings: [(move: Move, reading: Rule::Rule.Sweep.Expectations.Reading)] = []
                for move in moves {
                    do throws(Rule::Rule.Error) {
                        try await Rule.Application.Sweep.fetch(move.name, at: .init(sha: move.sha, owner: move.owner), into: fleet)
                        readings.append((move, try Rule.Application.Sweep.Expectations.reading(in: "\(fleet)/\(move.name)", after: move.was, through: move.sha)))
                    } catch {
                        failed += 1
                        Console.Output.error("\(move.name): \(error)\n")
                    }
                }
                for (move, findings) in zip(readings.map(\.move), Rule::Rule.Sweep.Expectations.Reading.findings(of: readings.map(\.reading))) {
                    var lines = ""
                    for finding in findings { lines += try finding.loosening(name: move.name, owner: move.owner).json.serialize() + "\n" }
                    try Rule.Application.Compose.write(lines, at: "\(work)/expectations-\(move.name).jsonl")
                    if !findings.isEmpty { print("\(move.name): \(findings.count) loosened") }
                }
                print("\(failed) repositories could not be read")
            } catch {
                Console.Output.error("rule codes sweep loosened: \(error)\n")
                Process.Exit.normal(2)
            }
        }
    }
#endif
