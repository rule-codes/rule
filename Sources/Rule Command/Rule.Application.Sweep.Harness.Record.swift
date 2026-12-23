#if Command
    package import Command
    import Console
    import Environment
    import File_System
    import JSON
    import Process
    package import Rule
    import Rule_Composition
    import Rule_Sweep

    extension Rule.Application.Sweep.Harness {
        package struct Record: Sendable, Command::Command.`Protocol` {
            package var work: Swift.String
            package var tool: Swift.String
            package var started: Swift.String
            package var rule: Swift.String
            package var run: Swift.String
            package var into: Swift.String

            package init(
                work: Swift.String = "work",
                tool: Swift.String = "",
                started: Swift.String = "",
                rule: Swift.String = "",
                run: Swift.String = "",
                into: Swift.String = "."
            ) {
                self.work = work
                self.tool = tool
                self.started = started
                self.rule = rule
                self.run = run
                self.into = into
            }
        }
    }

    extension Rule.Application.Sweep.Harness.Record {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "harness-record",
                abstract: "Write the record of a run of the harness from its results and its pushes.",
                discussion: """
                    The work directory holds the harness's results as harness-*.jsonl and the pushes as pushed.jsonl \
                    (both written by `rule codes sweep harness` and `push`; pushed.jsonl may be absent). The record is \
                    {tool, started, rule, run, totals, repositories}: each repository's line with its push, sorted by \
                    name. It is written to <into>/harness-<tool>-<started without colons>-<run id>.json, where the run \
                    id is the last part of --run. The totals go to standard output, and the summary in Markdown is \
                    added to the file GITHUB_STEP_SUMMARY names, when it is set. The exit status is 0 when the record \
                    is written, 2 when the work directory could not be read or the record not written.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The harness's work directory (default: work)."))
                Command::Command.Option(\.tool, name: .long(.literal("tool")), placeholder: "tool", help: .init(abstract: "The tool the harness ran: fix, rename or retire."))
                Command::Command.Option(\.started, name: .long(.literal("started")), placeholder: "time", help: .init(abstract: "When the run started, in RFC 3339."))
                Command::Command.Option(\.rule, name: .long(.literal("rule")), placeholder: "commit", help: .init(abstract: "The commit of rule the harness ran."))
                Command::Command.Option(\.run, name: .long(.literal("run")), placeholder: "address", help: .init(abstract: "The address of the workflow run."))
                Command::Command.Option(\.into, name: .long(.literal("into")), placeholder: "directory", help: .init(abstract: "The directory to write the record to (default: .)."))
            }
        }

        package static func name(tool: Swift.String, started: Swift.String, run: Swift.String) -> Swift.String {
            let stamp = started.filter { $0 != ":" }
            let id = run.split(separator: "/").last.map(Swift.String.init) ?? ""
            return "harness-\(tool)-\(stamp)-\(id).json"
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                var lines: [JSON] = []
                for entry in try Rule.Application.Sweep.Graph.entries(of: work).sorted() where entry.hasPrefix("harness-") && entry.hasSuffix(".jsonl") {
                    lines += try Rule.Application.Sweep.lines("\(work)/\(entry)")
                }
                let pushed = try Rule.Application.Sweep.lines("\(work)/pushed.jsonl")
                let record = Rule::Rule.Sweep.Harness.Record.json(lines: lines, pushed: pushed, tool: tool, started: started, rule: rule, run: run)
                try Rule.Application.Compose.make(into)
                let file = "\(into)/\(Self.name(tool: tool, started: started, run: run))"
                try Rule.Application.Compose.write(record.serialize() + "\n", at: file)
                print(file)
                print(record["totals"].serialize())
                if let summary = Environment.read("GITHUB_STEP_SUMMARY"), !summary.isEmpty {
                    let path = try Rule.Application.Compose.path(summary)
                    let before = File.System.Stat.exists(at: path) ? try Rule::Rule.Composition.text(at: path) : ""
                    try Rule.Application.Compose.write(before + Rule::Rule.Sweep.Harness.Record.summary(record), at: summary)
                }
            } catch {
                Console.Output.error("rule codes sweep harness-record: \(error)\n")
                Process.Exit.normal(2)
            }
        }
    }
#endif
