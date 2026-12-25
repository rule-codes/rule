#if Command
    package import Command
    import Console
    import File_System
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition
    import Rule_Sweep
    import Sweep

    extension Rule.Application.Sweep {
        // UNFROZEN: the command will gain options.
        package struct Reason: Sendable, Command::Command.`Protocol` {
            package var results: [Swift.String]
            package var logs: Swift.String

            package init(results: [Swift.String] = [], logs: Swift.String = "logs") {
                self.results = results
                self.logs = logs
            }
        }
    }

    extension Rule.Application.Sweep.Reason {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "reason",
                abstract: "Give each red result of a sweep the reason its log states.",
                discussion: """
                    Each <results> file holds one line of JSON for each package, as a sweep's group writes it; its log \
                    is <logs>/<name>.log. The detail of each red result that did not hang becomes the reason its log \
                    gives: the first compiler error with its file and line; the tests that failed (at most 10, and how \
                    many more); when the test process trapped or crashed, the tests that were running and the trap's \
                    message; and the log's lines around these, in at most 2,000 characters. A result whose log names \
                    none of these keeps its detail. A <results> named with a final slash is a folder: its files named \
                    results-*.jsonl, in the order of their names; a folder that does not exist gives none. The files are \
                    written in place. The exit status is 0 when they are written, 2 when one could not be read or written.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.logs, name: .long(.literal("logs")), placeholder: "directory", help: .init(abstract: "The folder of the packages' logs (default: logs)."))
                Command::Command.Positional<Self, Swift.String>.Many(
                    \.results,
                    name: "results",
                    placeholder: "results",
                    help: .init(abstract: "A file of results, one line of JSON for each package, or a folder of them (a final slash).")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                for file in try Self.files(results) {
                    var lines: [Swift.String] = []
                    for line in try Rule.Application.Sweep.lines(file) {
                        let result: Sweep::Sweep.Result
                        do throws(JSON.Error) { result = try .init(json: line) } catch { throw .configuration("a line of \(file) is no result: \(error)") }
                        let log = "\(logs)/\(result.name).log"
                        let path = try Rule.Application.Compose.path(log)
                        guard File.System.Stat.exists(at: path) else {
                            lines.append(result.json.serialize())
                            continue
                        }
                        let given = Rule::Rule.Sweep.Reason.result(result, log: try Rule::Rule.Composition.text(at: path))
                        if given != result { print("reason \(result.name): \(given.detail.prefix(200))") }
                        lines.append(given.json.serialize())
                    }
                    try Rule.Application.Compose.write(lines.map { $0 + "\n" }.joined(), at: file)
                }
            } catch {
                Console.Output.error("rule codes sweep reason: \(error)\n")
                Process.Exit.normal(2)
            }
        }
    }

    extension Rule.Application.Sweep.Reason {
        static func files(_ results: [Swift.String]) throws(Rule::Rule.Error) -> [Swift.String] {
            var files: [Swift.String] = []
            for given in results {
                guard given.hasSuffix("/") else {
                    files.append(given)
                    continue
                }
                guard File(try Rule.Application.Compose.path(given)).stat.isDirectory else { continue }
                let names = try Rule.Application.Sweep.Graph.entries(of: given)
                files += names.filter { $0.hasPrefix("results-") && $0.hasSuffix(".jsonl") }.sorted().map { given + $0 }
            }
            return files
        }
    }
#endif
