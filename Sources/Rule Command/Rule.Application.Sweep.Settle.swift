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
        package struct Settle: Sendable, Command::Command.`Protocol` {
            package var work: Swift.String
            package var sweeps: Swift.String
            package var platform: Swift.String
            package var aside: Swift.Bool

            package init(work: Swift.String = "work", sweeps: Swift.String = "work/sweeps", platform: Swift.String = "", aside: Swift.Bool = false) {
                self.work = work
                self.sweeps = sweeps
                self.platform = platform
                self.aside = aside
            }
        }
    }

    extension Rule.Application.Sweep.Settle {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "settle",
                abstract: "Hold a sweep's results against the runs before: a test that failed and passed on the same content is unstable.",
                discussion: """
                    It reads every results-*.jsonl in --work and <sweeps>/attempts/<platform>.jsonl, one line for each \
                    repository: the key it was last measured under, whether it passed under that key, the tests that \
                    failed under it, the tests that are unstable, and how many attempts in a row the machine or the \
                    network failed. A test that failed and passed under one key is unstable. The repository is then red \
                    and its result names the test in unstable, also in every later run, until its content, or that of a \
                    package beneath it, changes. The results are written in place, and so are the lines, unless --aside \
                    says that the run measured other commits than the newest. With <work>/list.json, a sweep of a list, a result \
                    or a check measured at another commit or version than the list's is first made notrun, with the reason. It writes machine=<reason> to \
                    GITHUB_OUTPUT when the machine or the network failed three attempts in a row of a repository in <work>/heads.json, else \
                    machine=. The exit status is 0, or 2 when a file could not be read or written.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The sweep's work directory (default: work)."))
                Command::Command.Option(
                    \.sweeps,
                    name: .long(.literal("sweeps")),
                    placeholder: "directory",
                    help: .init(abstract: "The checkout of the branch that keeps the records (default: work/sweeps).")
                )
                Command::Command.Option(\.platform, name: .long(.literal("platform")), placeholder: "platform", help: .init(abstract: "The platform of the sweep."))
                Command::Command.Flag(\.aside, name: .long(.literal("aside")), help: .init(abstract: "Judge the results and keep nothing for later runs."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                guard !platform.isEmpty else { throw .configuration("--platform names no platform") }
                let outage = try settle()
                try Rule.Application.Sweep.output(["machine=\(outage ?? "")"])
            } catch {
                Console.Output.error("rule codes sweep settle: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        func settle() throws(Rule::Rule.Error) -> Swift.String? {
            try Rule.Application.Sweep.Listing(in: work)?.hold()
            let folder = "\(sweeps)/attempts"
            let kept = "\(folder)/\(platform).jsonl"
            var steadiness = Rule::Rule.Sweep.Steadiness(lines: try Rule.Application.Sweep.lines(kept))
            var first = 0
            var unstable = 0
            for file in try Rule.Application.Sweep.Reason.files(["\(work)/"]) {
                var lines = ""
                for line in try Rule.Application.Sweep.lines(file) {
                    let result: Sweep::Sweep.Result
                    do throws(JSON.Error) { result = try .init(json: line) } catch { throw .configuration("a line of \(file) is no result: \(error)") }
                    let settled = steadiness.settle(result)
                    if settled.failedFirst { first += 1 }
                    unstable += settled.unstable?.count ?? 0
                    if let tests = settled.unstable, !tests.isEmpty { print("unstable \(settled.name): \(tests.joined(separator: ", "))") }
                    lines += settled.json.serialize() + "\n"
                }
                try Rule.Application.Compose.write(lines, at: file)
            }
            print("first failures: \(first), unstable tests: \(unstable)")
            if !aside {
                try Rule.Application.Compose.make(folder)
                try Rule.Application.Compose.write("*.jsonl merge=union\n", at: "\(folder)/.gitattributes")
                try Rule.Application.Compose.write(steadiness.lines.map { $0.serialize() + "\n" }.joined(), at: kept)
            }
            let heads = "\(work)/heads.json"
            guard File.System.Stat.exists(at: try Rule.Application.Compose.path(heads)) else { return steadiness.outage(among: []) }
            return steadiness.outage(among: Swift.Set(try Rule.Application.Sweep.heads(heads).map { "\($0.value.owner)/\($0.key)" }))
        }
    }
#endif
