#if Command
    package import Command
    import Console
    import Environment
    import File_System
    import Git
    import JSON
    import Package_Manager
    import Package_Manager_Model
    import Process
    package import Rule
    import Rule_Composition
    import Rule_Fork
    import Rule_Source_Workspace
    import Rule_Sweep

    extension Rule.Application.Fork {
        package struct Oracle: Sendable, Command::Command.`Protocol` {
            package var directories: [Swift.String]
            package var work: Swift.String
            package var output: Swift.String
            package var inventory: Swift.String

            package init(
                directories: [Swift.String] = [],
                work: Swift.String = "",
                output: Swift.String = "",
                inventory: Swift.String = ""
            ) {
                self.directories = directories
                self.work = work
                self.output = output
                self.inventory = inventory
            }
        }
    }

    extension Rule.Application.Fork.Oracle {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "oracle",
                abstract: "Build and run the upstream's tests against the fork, and write each gap.",
                discussion: """
                    Each directory is the checkout of a fork (default: the current directory); the forks are checked \
                    in the order given, so name a fork after the forks it depends on. A fork's row in rule.codes' \
                    inventory, found by origin's address, names its upstream and the version it matches. The command \
                    clones the upstream at that version's tag into the work directory and writes a package there: the \
                    fork's manifests and links to the fork's files, with the upstream's Tests in the place of the \
                    fork's. Nothing in the fork's checkout is written. It builds the tests; each test file with a \
                    compiler's error is set aside and the rest is built again, round after round, until what is left \
                    compiles. Then it runs the tests in parallel, so that XCTest writes its report too, and counts \
                    the upstream's tests and the fork's own that ran. When tests fail, it runs the upstream's tests at its tag \
                    the same way, in a fresh clone; a test that fails there too is named in the output and is no gap. A gap is a test target of the upstream that the \
                    fork's manifest does not declare, a compiler's error in a test file, a test case that fails, or a run that does \
                    not end. A file set aside in one round can break the files that use it, so a gap of a later round \
                    may follow from an earlier one; each gap says its round. The gaps are written as JSON Lines to \
                    --output (default: gaps.jsonl in the first fork's work directory), and the builds' and the run's output to \
                    logs in the work directory. An error in the fork's own files stops the command. The fork's README \
                    lists its accepted differences under a heading `## What differs from …`, one item each, that \
                    starts with the gap's kind and its subject in code: "- test `Suite.name`: reason" (a target's \
                    name, a test file or its directory, a test or its suite; `run` with any subject). A gap that an \
                    item lists is written with `listed`; an item of these kinds without a gap is a finding of kind \
                    `listed`; an item of no gap kind is written as `unchecked`. The exit status is 0 when every gap \
                    is listed and every listed item has a gap, 1 otherwise, 2 when the oracle could not run.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.work,
                    name: .long(.literal("work")),
                    placeholder: "directory",
                    help: .init(abstract: "Where each fork gets a directory for its upstream's clone and its package (default: under TMPDIR).")
                )
                Command::Command.Option(
                    \.output,
                    name: .long(.literal("output")),
                    placeholder: "file",
                    help: .init(abstract: "The file the gaps are written to, as JSON Lines.")
                )
                Command::Command.Option(
                    \.inventory,
                    name: .long(.literal("inventory")),
                    placeholder: "path",
                    help: .init(abstract: Rule.Inventory.help)
                )
                Command::Command.Positional<Self, Swift.String>.Many(
                    \.directories,
                    name: "directories",
                    placeholder: "directory",
                    arity: .atLeast(0),
                    help: .init(abstract: "A fork's checkout (default: the current directory).")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let code: Swift.Int32
            do throws(Rule::Rule.Error) {
                var lines = ""
                var file = output
                var failed = false
                for directory in directories.isEmpty ? ["."] : directories {
                    let checked = try await check(directory)
                    lines += checked.lines
                    if checked.failed { failed = true }
                    if file.isEmpty { file = "\(checked.work)/gaps.jsonl" }
                    try Rule.Application.Compose.write(lines, at: file)
                }
                print("rule codes fork oracle: the gaps are in \(file)")
                code = failed ? 1 : 0
            } catch {
                Console.Output.error("rule codes fork oracle: \(error)\n")
                code = 2
            }
            Process.Exit.normal(code)
        }
    }

    extension Rule.Application.Fork.Oracle {
        static let left: Swift.Set<Swift.String> = ["Tests", ".build", ".git", ".source", ".swiftpm", "Package.resolved"]

        static let rounds: Swift.Int = 40

        private func check(
            _ directory: Swift.String
        ) async throws(Rule::Rule.Error) -> (lines: Swift.String, work: Swift.String, failed: Swift.Bool) {
            let (subject, checkout) = try await Rule.Application.Fork.subject(of: directory, inventory: inventory)
            let repository = subject.repository
            let revision = subject.revision
            let upstream = subject.upstream
            let matches = subject.matches
            let work = try Rule.Application.Fork.work(self.work, tool: "oracle", for: repository)
            let package = "\(work)/package"
            let clone = "\(work)/upstream"
            let logs = "\(work)/logs"
            let report = "\(work)/xunit.xml"
            let targets = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                let reports = [report, "\(work)/upstream-xunit.xml"].flatMap { [$0, $0.replacing(".xml", with: "-swift-testing.xml")] }
                for stale in [package, clone, logs] + reports {
                    Rule.Application.Sweep.remove(stale)
                }
                try Rule.Application.Compose.make(package)
                try Rule.Application.Compose.make(logs)
                let theirs = try Self.lay(upstream, at: matches, to: clone)
                let ours = try Self.tests(of: "\(checkout)")
                for entry in try Rule.Application.Sweep.Graph.entries(of: "\(checkout)") where !Self.left.contains(entry) {
                    if entry.hasPrefix("Package"), entry.hasSuffix(".swift") {
                        let text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(checkout)/\(entry)"))
                        try Rule.Application.Compose.write(text, at: "\(package)/\(entry)")
                    } else {
                        try Rule::Rule.Composition.link(at: "\(package)/\(entry)", to: "\(checkout)/\(entry)")
                    }
                }
                try Rule::Rule.Composition.link(at: "\(package)/Tests", to: "\(clone)/Tests")
                return (theirs: theirs, ours: ours.map(\.name))
            }
            var gaps = Rule::Rule.Fork.Oracle.gaps(targets: targets.theirs, declared: targets.ours)
            let tool = Rule.Application.Compose()
            let built = File.Directory(try Rule.Application.Compose.path(package))
            let roots = [package: "", "\(checkout)": "", "\(clone)/Tests": "Tests"]
            var aside: [Swift.String] = []
            var number = 0
            building: while true {
                number += 1
                guard number <= Self.rounds else {
                    throw .process("the tests still do not compile after \(Self.rounds) builds; see \(logs)")
                }
                let build = try await tool.swift(["build", "--build-tests"], in: built, log: "\(logs)/build-\(number).log")
                var succeeded = false
                if case .exited(code: 0) = build.status { succeeded = true }
                switch Rule::Rule.Fork.Oracle.Round(output: build.text, succeeded: succeeded, roots: roots, number: number) {
                case .compiled:
                    break building

                case .stopped(let line):
                    throw .process("build \(number) failed outside the upstream's tests: \(line); see \(logs)/build-\(number).log")

                case .aside(let found, let files):
                    print("build \(number): \(found.count) errors, \(files.count) test files set aside")
                    gaps += found
                    aside += files
                    try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                        for file in files { Rule.Application.Sweep.remove("\(package)/\(file)") }
                    }
                }
            }
            let run = try await tool.swift(
                ["test", "--skip-build", "--parallel", "--xunit-output", report],
                in: built,
                log: "\(logs)/test.log",
                timeout: .seconds(3600)
            )
            var reports: [Swift.String] = []
            for file in [report, report.replacing(".xml", with: "-swift-testing.xml")] {
                do { reports.append(try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path(file))) } catch {}
            }
            let failures = Rule::Rule.Sweep.XUnit.failures(in: reports)
            var theirs: [Rule::Rule.Sweep.XUnit.Failure] = []
            if !failures.isEmpty {
                let removed = aside
                try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                    _ = try Self.lay(upstream, at: matches, to: clone, without: removed)
                }
                theirs = try await Self.failures(of: clone, report: "\(work)/upstream-xunit.xml", log: "\(logs)/upstream-test.log")
            }
            let split = Rule::Rule.Fork.Oracle.gaps(failures: failures, upstream: theirs)
            gaps += split.fork
            for shared in split.upstream {
                print("test fails at \(upstream) \(matches) too, so it is no gap of the fork: \(shared.symbol): \(shared.message)")
            }
            var ended = false
            if case .exited(code: 0) = run.status { ended = true }
            if failures.isEmpty, !ended || Rule::Rule.Composition.Log.failed(in: run.text) {
                let line = Rule::Rule.Composition.Log.failure(in: run.text) ?? "swift test ended \(run.status) and reported no failed test"
                gaps.append(.init(kind: .run, message: line))
            }
            let accepted = Rule.Application.Fork.accepted(of: checkout)
            let review = accepted.review(gaps)
            for gap in gaps {
                let place = gap.file.isEmpty ? "" : " \(gap.file):\(gap.line):\(gap.column):"
                let listed = review.accepted.contains(gap) ? " (listed in the README)" : ""
                print("\(gap.kind.rawValue)\(gap.round > 0 ? " (build \(gap.round))" : "")\(listed):\(place) \(gap.message)")
            }
            let readme = Rule.Application.Fork.lines(accepted, stale: review.stale, of: subject)
            let count = Rule::Rule.Fork.Oracle.Count(reports: reports, upstream: targets.theirs)
            print(
                "rule codes fork oracle: \(repository)@\(revision.prefix(12)) against \(upstream) \(matches): "
                    + "\(aside.count) test files set aside in \(number) builds, \(count.upstream) upstream tests and "
                    + "\(count.own) of the fork's own run, \(failures.count) failed, \(split.upstream.count) of them at the upstream's tag too, "
                    + "\(gaps.count) gaps, "
                    + "\(review.unlisted.count) not listed in the README, \(review.stale.count) listed without a gap, "
                    + "\(accepted.unchecked.count) README differences not checked"
            )
            let written = gaps.map { $0.json(of: subject, in: review).serialize() + "\n" }.joined()
            return (written + readme, work, !review.unlisted.isEmpty || !review.stale.isEmpty)
        }

        static func lay(
            _ upstream: Swift.String,
            at version: Swift.String,
            to clone: Swift.String,
            without aside: [Swift.String] = []
        ) throws(Rule::Rule.Error) -> [Swift.String] {
            try Rule.Application.Fork.clone(upstream, at: version, to: clone)
            let targets = try Self.tests(of: clone)
            for target in targets {
                guard target.directory.hasPrefix("Tests/") else {
                    throw .configuration("the upstream's test target \(target.name) is in \(target.directory), not in Tests")
                }
                try Rule.Application.Compose.write(
                    "// rule codes fork oracle: this file keeps the target when every other file is set aside.\n",
                    at: "\(clone)/\(target.directory)/RuleForkOracle.swift"
                )
            }
            for file in aside { Rule.Application.Sweep.remove("\(clone)/\(file)") }
            return targets.map(\.name)
        }

        private static func failures(
            of clone: Swift.String,
            report: Swift.String,
            log: Swift.String
        ) async throws(Rule::Rule.Error) -> [Rule::Rule.Sweep.XUnit.Failure] {
            _ = try await Rule.Application.Compose().swift(
                ["test", "--parallel", "--xunit-output", report],
                in: File.Directory(try Rule.Application.Compose.path(clone)),
                log: log,
                timeout: .seconds(3600)
            )
            var reports: [Swift.String] = []
            for file in [report, report.replacing(".xml", with: "-swift-testing.xml")] {
                do { reports.append(try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path(file))) } catch {}
            }
            return Rule::Rule.Sweep.XUnit.failures(in: reports)
        }

        private static func tests(of checkout: Swift.String) throws(Rule::Rule.Error) -> [(name: Swift.String, directory: Swift.String)] {
            let member = try Rule::Rule.Composition.Member(checkout: File.Directory(try Rule.Application.Compose.path(checkout)))
            return member.manifest.targets.filter { $0.kind == .test }.map { target in
                (name: "\(target.name)", directory: target.path?.string ?? "Tests/\(target.name)")
            }
        }
    }
#endif
