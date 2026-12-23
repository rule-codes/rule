#if Command
    package import Command
    import File_System
    import JSON
    import Process
    package import Rule
    import Rule_Composition
    import Rule_Fork

    extension Rule.Application.Fork {
        // UNFROZEN: the command will gain options.
        package struct Eval: Sendable, Command::Command.`Protocol` {
            package var directory: [Swift.String]
            package var revision: Swift.String
            package var suite: Swift.String
            package var work: Swift.String
            package var inventory: Swift.String

            package init(
                directory: [Swift.String] = [],
                revision: Swift.String = "",
                suite: Swift.String = "",
                work: Swift.String = "",
                inventory: Swift.String = ""
            ) {
                self.directory = directory
                self.revision = revision
                self.suite = suite
                self.work = work
                self.inventory = inventory
            }
        }
    }

    extension Rule.Application.Fork.Eval {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "eval",
                abstract: "Build, test and time a fork at one revision, and print one JSON report.",
                discussion: """
                    Run it on the checkout of a fork (default: the current directory), with --revision for a commit \
                    other than HEAD, such as the untouched upstream commit before gutting. It clones the checkout \
                    into the work directory, so the checkout is not touched. It builds in release, runs the tests, \
                    runs each executable target of the manifest whose name has "benchmark" or whose path is under \
                    Benchmarks, and with --suite runs a package of its own benchmarks against the fork: the package \
                    depends on the fork by .package(path: "../fork") and each executable of it prints one JSON object \
                    per measure, {"name": …, "unit": …, "value": …}. The same suite runs against any revision. The \
                    report names the fork, the commit, the platform, the fork's own declarations and lines, each \
                    step with its seconds and, for tests, their number, and each measure the suite printed. The exit \
                    status is 0 when every step passed, 1 when one failed, and 2 when the fork could not be measured.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.revision,
                    name: .long(.literal("revision")),
                    placeholder: "commit",
                    help: .init(abstract: "The commit to measure (default: HEAD).")
                )
                Command::Command.Option(
                    \.suite,
                    name: .long(.literal("suite")),
                    placeholder: "directory",
                    help: .init(abstract: "A package of benchmarks against the fork at ../fork.")
                )
                Command::Command.Option(
                    \.work,
                    name: .long(.literal("work")),
                    placeholder: "directory",
                    help: .init(abstract: "Where each fork gets a directory for its clone (default: under TMPDIR).")
                )
                Command::Command.Option(
                    \.inventory,
                    name: .long(.literal("inventory")),
                    placeholder: "path",
                    help: .init(abstract: Rule.Inventory.help)
                )
                Command::Command.Positional<Self, Swift.String>.Many(
                    \.directory,
                    name: "directory",
                    placeholder: "directory",
                    arity: .atLeast(0),
                    help: .init(abstract: "The fork's checkout (default: the current directory).")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let checkout = directory.first ?? "."
            do throws(Rule::Rule.Error) {
                let report = try await measure(checkout)
                print(report.json.serialize())
                Process.Exit.normal(report.green ? 0 : 1)
            } catch {
                print("rule codes fork eval: \(checkout): not measured: \(error)")
                Process.Exit.normal(2)
            }
        }
    }

    extension Rule.Application.Fork.Eval {
        private func measure(_ directory: Swift.String) async throws(Rule::Rule.Error) -> Rule::Rule.Fork.Eval {
            var (subject, checkout) = try await Rule.Application.Fork.subject(of: directory, inventory: inventory)
            let work = try Rule.Application.Fork.work(self.work, tool: "eval", for: subject.repository)
            let clone = "\(work)/fork"
            Rule.Application.Sweep.remove(clone)
            try await Self.git(["clone", "--quiet", checkout, clone])
            if !revision.isEmpty { try await Self.git(["-C", clone, "checkout", "--quiet", revision, "--"]) }
            subject.revision = try await Self.git(["-C", clone, "rev-parse", "HEAD"]).trimmingWhitespace
            let own = Rule::Rule.Fork.Own(files: try Rule.Application.Fork.Own.sources(of: clone))
            var steps: [Rule::Rule.Fork.Eval.Step] = []
            steps.append(await Self.step("build", ["swift", "build", "-c", "release", "--package-path", clone]).step)
            if steps.allSatisfy(\.passed) {
                var tested = await Self.step("test", ["swift", "test", "-c", "release", "--package-path", clone])
                tested.step.tests = Rule::Rule.Fork.Eval.Step.tests(in: tested.output)
                steps.append(tested.step)
                let manifest = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(clone)/Package.swift"))
                for name in Rule::Rule.Fork.Eval.benchmarks(in: manifest) {
                    steps.append(await Self.step("benchmark \(name)", ["swift", "run", "-c", "release", "--package-path", clone, name]).step)
                }
            }
            var measures: [Rule::Rule.Fork.Eval.Measure] = []
            if !suite.isEmpty, steps.allSatisfy(\.passed) {
                let copy = "\(work)/suite"
                try await Rule.Application.Conformances.copy(try Rule.Application.Conformances.absolute(suite), to: copy, build: ".build")
                let manifest = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(copy)/Package.swift"))
                for name in Rule::Rule.Fork.Eval.executables(in: manifest) {
                    let ran = await Self.step("suite \(name)", ["swift", "run", "-c", "release", "--package-path", copy, name])
                    steps.append(ran.step)
                    measures += Rule::Rule.Fork.Eval.Measure.all(in: ran.output)
                }
            }
            return .init(
                subject: subject,
                platform: Rule.Application.Compose.platformName,
                declarations: own.declarations.count,
                lines: own.lines,
                steps: steps,
                measures: measures
            )
        }

        @discardableResult
        private static func git(_ arguments: [Swift.String]) async throws(Rule::Rule.Error) -> Swift.String {
            let result = try await Rule.Application.Sweep.Lint.run(["git"] + arguments)
            guard result.code == 0 else { throw .repository("git \(arguments.joined(separator: " ")) failed: \(result.err)") }
            return result.out
        }

        private static func step(
            _ name: Swift.String,
            _ program: [Swift.String]
        ) async -> (step: Rule::Rule.Fork.Eval.Step, output: Swift.String) {
            let clock = ContinuousClock()
            let started = clock.now
            let result: (code: Swift.Int, out: Swift.String, err: Swift.String)
            do throws(Rule::Rule.Error) {
                result = try await Rule.Application.Sweep.Lint.run(program)
            } catch {
                result = (127, "", "\(error)")
            }
            let seconds = Swift.Int((clock.now - started).components.seconds)
            return (.init(name: name, passed: result.code == 0, seconds: seconds), result.out + "\n" + result.err)
        }
    }

    extension Swift.String {
        fileprivate var trimmingWhitespace: Swift.String {
            Swift.String(drop(while: \.isWhitespace).reversed().drop(while: \.isWhitespace).reversed())
        }
    }
#endif
