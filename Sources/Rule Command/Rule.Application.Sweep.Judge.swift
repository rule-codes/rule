#if Command
    package import Command
    import Console
    import Environment
    import File_System
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition
    import Rule_Sweep

    extension Rule.Application.Sweep {
        package struct Judge: Sendable, Command::Command.`Protocol` {
            package var check: Swift.String
            package var work: Swift.String
            package var measured: Swift.Bool

            package init(check: Swift.String = "", work: Swift.String = "work", measured: Swift.Bool = false) {
                self.check = check
                self.work = work
                self.measured = measured
            }
        }
    }

    extension Rule.Application.Sweep.Judge {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "judge",
                abstract: "Decide whether a run of a check measured: the package that must fail failed, or the sweep gave a green or a red.",
                discussion: """
                    Without --measured it reads what was measured of the package rule codes sweep fixture wrote into \
                    --work: results.jsonl for a platform, <check>-1.jsonl for a check. The run measured when the \
                    package fails for its stated reason, which rule codes sweep fixture names for each check; a reason \
                    that is a text is looked for in the line's detail and in the logs under logs/, composed/logs/, \
                    checklogs/, reportlogs/ and lintlogs/ (for interface, in the log census interface wrote of its package). With --measured it reads every results-*.jsonl of the sweep's work and plan.json: the sweep \
                    measured when a result is green or red, or nothing planned was left unmeasured (every result is \
                    excepted, offplatform, notbuilt or empty, or needs a repository the runner cannot read). The reason it did not measure is written to \
                    GITHUB_OUTPUT as reason=. With --measured, how many packages did not run, for each cause, is printed and \
                    added to the file GITHUB_STEP_SUMMARY names. The exit status is 0 when it measured, 1 when it did not, 2 when the \
                    check is not named.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.check, name: .long(.literal("check")), placeholder: "check", help: .init(abstract: "A platform of the sweep, or a check."))
                Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The work directory (default: work)."))
                Command::Command.Flag(\.measured, name: .long(.literal("measured")), help: .init(abstract: "Judge the whole sweep's results, not the fixture."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            guard !check.isEmpty else {
                Console.Output.error("rule codes sweep judge: --check names no check\n")
                Process.Exit.normal(2)
            }
            var verdict: (failed: Swift.Bool, detail: Swift.String)
            do throws(Rule::Rule.Error) {
                verdict = measured ? try sweep() : try fixture()
            } catch {
                verdict = (false, "what was measured cannot be read: \(error)")
            }
            print("\(check): \(verdict.detail)")
            if !verdict.failed {
                let reason = verdict.detail.replacing("\n", with: " ")
                do throws(Rule::Rule.Error) {
                    try Rule.Application.Sweep.output(["reason=\(reason.prefix(500))"])
                } catch {
                    Console.Output.error("rule codes sweep judge: \(error)\n")
                }
                Process.Exit.normal(1)
            }
        }

        func fixture() throws(Rule::Rule.Error) -> (failed: Swift.Bool, detail: Swift.String) {
            let kind = Rule::Rule.Sweep.Fixture(check: check)
            let results = try Rule.Application.Sweep.lines("\(work)/\(Rule::Rule.Sweep.Fixture.results(of: check))")
            var logs = ""
            if check == "interface" {
                logs = try Self.text(at: "\(work)/reportlogs/\(Rule::Rule.Sweep.Fixture.unbuilt).interface.txt")
            } else {
                for folder in ["logs", "composed/logs", "checklogs", "reportlogs", "lintlogs"] {
                    logs += try Self.text(under: "\(work)/\(folder)")
                }
            }
            return kind.judge(check: check, results: results, logs: logs)
        }

        func sweep() throws(Rule::Rule.Error) -> (failed: Swift.Bool, detail: Swift.String) {
            var results: [JSON] = []
            for name in try Rule.Application.Sweep.Graph.entries(of: work).sorted() where name.hasPrefix("results-") && name.hasSuffix(".jsonl") {
                results += try Rule.Application.Sweep.lines("\(work)/\(name)")
            }
            let plan = Rule::Rule.Composition.Plan(json: try Rule.Application.Sweep.read("\(work)/plan.json"))
            let planned = !plan.parts.isEmpty
            results += Rule::Rule.Sweep.Notrun.lost(by: plan, results: results)
            let summary = Rule::Rule.Sweep.Notrun(results: results).summary(of: check, among: results.count)
            print(summary, terminator: "")
            if let file = Environment.read("GITHUB_STEP_SUMMARY"), !file.isEmpty {
                try Rule.Application.Compose.write(try Self.text(at: file) + summary, at: file)
            }
            guard Rule::Rule.Sweep.Fixture.measured(results: results, planned: planned) else {
                return (false, "the sweep gave no green and no red: \(results.count) results")
            }
            return (true, "the sweep measured: \(results.count) results")
        }

        static func text(at file: Swift.String) throws(Rule::Rule.Error) -> Swift.String {
            let path = try Rule.Application.Compose.path(file)
            guard File(path).stat.isFile else { return "" }
            return try Rule::Rule.Composition.text(at: path)
        }

        static func text(under directory: Swift.String) throws(Rule::Rule.Error) -> Swift.String {
            let root = try Rule.Application.Compose.path(directory)
            guard File(root).stat.isDirectory else { return "" }
            var text = ""
            for name in try Rule.Application.Sweep.Graph.entries(of: directory).sorted() {
                let path = try Rule.Application.Compose.path("\(directory)/\(name)")
                guard File(path).stat.isFile else { continue }
                text += try Rule::Rule.Composition.text(at: path)
            }
            return text
        }
    }
#endif
