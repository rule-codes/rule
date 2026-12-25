#if Command
    import Git
    package import Command
    import File_System
    import JSON
    import Process
    import Process_Current
    import Product_Macro
    package import Rule
    import Rule_Composition
    import Rule_Fork

    extension Rule.Application.Fork {
        // UNFROZEN: the command will gain options.
        @Memberwise
        package struct Eval: Sendable, Command::Command.`Protocol` {
            package var directory: [Swift.String] = []
            package var revision: Swift.String = ""
            package var work: Swift.String = ""
            package var output: Swift.String = ""
            package var inventory: Swift.String = ""
            package var comparison: Swift.String = ""
            package var minutes: Swift.Int = 40
        }
    }

    extension Rule.Application.Fork.Eval {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "eval",
                abstract: "Measure the speed of a fork beside its untouched original, in one run.",
                discussion: """
                    Run it on the checkout of a fork (default: the current directory), with --revision for a commit \
                    other than HEAD. It clones the checkout and the original, at the baseline that rule.codes' \
                    inventory states for the version the fork matches, into the work directory, builds both in release and gives both one load. The \
                    load is the first of these that gives a measure on both sides: the original's own benchmark \
                    targets, on package-benchmark, on swift-collections-benchmark or plain executables; a package \
                    of benchmarks that the fork holds in the folder Benchmarks and the original does not, which \
                    names the fork by .package(path: "../"), or else the program of `rule codes fork input`, each \
                    operation by itself over the first inputs that both sides answer alike; the original's test suites, which is a weak load. Each \
                    benchmark or suite is a process of its own, so its counts are its own; what a process costs \
                    that runs nothing is taken off. Measured are the allocations, the instructions, and the CPU \
                    and wall time. The instructions are counted by the system where it can, else on Linux by \
                    valgrind where it is installed; a program that valgrind cannot run has none. A task of \
                    swift-collections-benchmark has its instructions counted only where its time is worse than \
                    the original's by a fifth or census holds a count of it. A gap is a count of \
                    allocations or instructions more than 5% above the original's; time is shown and never judged. \
                    A count whose ratio to the original is more than 5% above the lowest one that census holds \
                    (--comparison) is named as worse than reached. --output takes the measures as one JSON object. \
                    The exit status is 0 when something was measured, with or without gaps, and 2 when nothing was.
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
                    \.work,
                    name: .long(.literal("work")),
                    placeholder: "directory",
                    help: .init(abstract: "Where each fork gets a directory for both sides (default: under TMPDIR).")
                )
                Command::Command.Option(
                    \.output,
                    name: .long(.literal("output")),
                    placeholder: "file",
                    help: .init(abstract: "The file the measures are written to, as one JSON object.")
                )
                Command::Command.Option(
                    \.inventory,
                    name: .long(.literal("inventory")),
                    placeholder: "path",
                    help: .init(abstract: Rule.Inventory.help)
                )
                Command::Command.Option(
                    \.comparison,
                    name: .long(.literal("comparison")),
                    placeholder: "path",
                    help: .init(abstract: "A local copy of census's comparison of the fork with its original (default: fetched from rule.codes).")
                )
                Command::Command.Option(
                    \.minutes,
                    name: .long(.literal("minutes")),
                    placeholder: "count",
                    help: .init(abstract: "How long it may take; a benchmark not reached by then is named as not measured (default: 40).")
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
                let (eval, worse) = try await measure(checkout)
                if !output.isEmpty { try Rule.Application.Compose.write(eval.json.serialize() + "\n", at: output) }
                for line in Self.lines(of: eval, worse: worse) { print(line) }
                Process.Exit.normal(eval.measures.isEmpty ? 2 : 0)
            } catch {
                print("rule codes fork eval: \(checkout): not measured: \(error)")
                Process.Exit.normal(2)
            }
        }
    }

    extension Rule.Application.Fork.Eval {
        static func lines(
            of eval: Rule::Rule.Fork.Eval,
            worse: [(measure: Rule::Rule.Fork.Eval.Measure, reached: Swift.Int)]
        ) -> [Swift.String] {
            let judged = eval.measures.filter(\.metric.judged)
            let head =
                "rule codes fork eval: \(eval.subject.repository)@\(eval.subject.revision.description.prefix(12)) beside \(eval.subject.upstream) "
                + "\(eval.subject.matches) on \(eval.platform), under \(eval.load.said): \(judged.count) counts of "
                + "\(Swift.Set(eval.measures.map(\.suite)).count) benchmarks, \(eval.gaps.count) gaps, \(worse.count) worse than reached, "
                + "\(eval.unmeasured.count) not measured, in \(eval.seconds) s"
            return worse.map { "worse than reached (\(Rule::Rule.Fork.Eval.Measure.times($0.reached))): \($0.measure.said)" }
                + eval.gaps.map { "gap: \($0.said)" }
                + eval.unmeasured.map { "not measured: \($0.suite): \($0.reason)" }
                + [head]
        }

        private func measure(
            _ directory: Swift.String
        ) async throws(Rule::Rule.Error) -> (eval: Rule::Rule.Fork.Eval, worse: [(measure: Rule::Rule.Fork.Eval.Measure, reached: Swift.Int)]) {
            let clock = ContinuousClock()
            let started = clock.now
            let end = started.advanced(by: .seconds(minutes * 60))
            var (subject, checkout) = try await Rule.Application.Fork.subject(of: directory, inventory: inventory)
            guard let baseline = try await Rule.Inventory.obtain(inventory)[subject.repository.description]?.baseline else {
                throw .configuration("rule.codes' inventory states no baseline of \(subject.repository) at \(subject.matches), the version it matches")
            }
            let work = try Rule.Application.Fork.work(self.work, tool: "eval", for: subject.repository.description)
            let sides = Sides(work: work, name: Self.name(of: subject.upstream))
            let taken = try await sides.take(checkout, at: revision.isEmpty ? subject.revision.description : revision, beside: subject.upstream, at: baseline)
            guard let measured = Git::Git.Object.ID(rawValue: taken) else { throw .repository("\(taken) is not a commit") }
            subject.revision = measured
            let platform = Rule.Application.Compose.platformName
            let stored = await stored(of: subject)
            let counter = try await Counter(work: work, end: end)
            var unmeasured: [Rule::Rule.Fork.Eval.Unmeasured] = []
            for load in Rule::Rule.Fork.Eval.Load.allCases {
                let reached = Rule::Rule.Fork.Eval.Reached(comparison: stored, on: platform, under: load)
                let found: Found
                do throws(Rule::Rule.Error) {
                    switch load {
                    case .benchmarks: found = try await sides.benchmarks(counter, reached: reached)
                    case .package: found = try await sides.package(counter, reached: reached)
                    case .tests: found = try await sides.tests(subject, counter)
                    }
                } catch {
                    unmeasured.append(.init(suite: load.said, reason: "\(error)"))
                    continue
                }
                unmeasured += found.unmeasured
                guard !found.measures.isEmpty else { continue }
                let seconds = Swift.Int((clock.now - started).components.seconds)
                let eval = Rule::Rule.Fork.Eval(
                    subject: subject,
                    baseline: baseline,
                    platform: platform,
                    load: load,
                    seconds: seconds,
                    measures: found.measures,
                    unmeasured: unmeasured
                )
                return (eval, reached.worse(in: found.measures))
            }
            throw .process(unmeasured.map { "\($0.suite): \($0.reason)" }.joined(separator: "; "))
        }

        private func stored(of subject: Rule::Rule.Fork.Oracle.Subject) async -> JSON {
            do throws(Rule::Rule.Error) {
                return try await Rule.Application.Fork.comparison(of: subject.repository.description, matching: subject.matches, at: comparison)
            } catch {
                print("rule codes fork eval: \(error); no count is compared with one that was reached")
                return .null
            }
        }

        static func name(of upstream: Swift.String) -> Swift.String {
            let last = upstream.split(separator: "/").last.map(Swift.String.init) ?? upstream
            return last.hasSuffix(".git") ? Swift.String(last.dropLast(4)) : last
        }
    }
#endif
