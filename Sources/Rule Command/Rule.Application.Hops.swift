#if Command
    package import Command
    import Console
    import File_System
    import JSON
    import Object_Code
    import Process
    package import Rule

    extension Rule.Application {
        package struct Hops: Sendable, Command::Command.`Protocol` {
            package var build: Swift.String
            package var lines: Swift.Bool
            package var all: Swift.Bool
            package var check: Swift.Bool
            package var json: Swift.Bool

            package init(
                build: Swift.String = ".build",
                lines: Swift.Bool = false,
                all: Swift.Bool = false,
                check: Swift.Bool = false,
                json: Swift.Bool = false
            ) {
                self.build = build
                self.lines = lines
                self.all = all
                self.check = check
                self.json = json
            }
        }
    }

    extension Rule.Application.Hops {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "hops",
                abstract: "Say which Swift functions of a release build can change executor or start a task.",
                discussion: """
                    Run it in a package directory after `swift build -c release`, on Linux or macOS. It reads every \
                    x86-64 ELF or arm64 Mach-O object file of the release build, the package's and its dependencies', so calls between packages \
                    resolve, and builds nothing. For the package of the current directory it prints how many of its \
                    Swift functions can change executor (a call that reaches swift_task_switch), how many start a task \
                    and change no executor, how many reach code it cannot see, and how many do neither; --lines adds \
                    each function that can change executor with the source lines of those calls, and --all prints the \
                    count of every package of the build. The verdicts are rule-codes/object-code's Object Code.Hop. A \
                    switch to the executor a task is already on makes no hop, so the count is an upper bound. The exit \
                    status is 0, or 2 when the objects could not be read. --json prints instead one JSON object \
                    per package shown: package, functions, switches, spawns, unknown and neither.

                    --check is the hop check of a package instead: it finds the counted hop suites under Tests (a file \
                    whose first line is an `#if` with `!DEBUG` and that reads an executor's or actor's `.hops`), \
                    builds the tests in release with testing enabled, runs those suites, and passes when counted tests \
                    ran and every count held. A counted hop suite runs the actor under test on an executor that counts \
                    (Executor.Hop.Count) and expects a ceiling. Its exit status is 0 on a pass, 1 on a fail (no counted \
                    suite, a failed build, a failed count, or no counted test ran) and 2 when it could not run.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.build,
                    name: .long(.literal("build")),
                    placeholder: "directory",
                    help: .init(abstract: "The build directory (default: .build).")
                )
                Command::Command.Flag(
                    \.lines,
                    name: .long(.literal("lines")),
                    help: .init(abstract: "List each function that can change executor, with the lines of those calls.")
                )
                Command::Command.Flag(
                    \.all,
                    name: .long(.literal("all")),
                    help: .init(abstract: "Print the count of every package of the build.")
                )
                Command::Command.Flag(
                    \.json,
                    name: .long(.literal("json")),
                    help: .init(abstract: "Print one JSON object per package shown, with its counts.")
                )
                Command::Command.Flag(
                    \.check,
                    name: .long(.literal("check")),
                    help: .init(abstract: "Run the package's counted hop suites in a release build, and pass when every count held.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let code: Swift.Int32
            do throws(Rule::Rule.Error) {
                if check {
                    let verdict = try await Rule.Application.Allocations.verdict(
                        suites: Rule.Application.Allocations.countedSuites(under: "Tests", where: Self.isCountedSuite),
                        flags: ["-Xswiftc", "-enable-testing"]
                    )
                    print(Self.line(verdict))
                    let status: Swift.Int32 = if case .pass = verdict { 0 } else { 1 }
                    Process.Exit.normal(status)
                }
                try report()
                code = 0
            } catch {
                Console.Output.error("rule codes hops: \(error)\n")
                code = 2
            }
            Process.Exit.normal(code)
        }

        private func report() throws(Rule::Rule.Error) {
            let root: File.Path
            do throws(File.System.Canonical.Error) {
                root = try File.System.Canonical.resolve(".")
            } catch {
                throw .filesystem("cannot resolve the current directory: \(error)")
            }
            let package = "\(root)".split(separator: "/").last.map(Swift.String.init) ?? ""
            let objects = try Rule.Application.Allocations.objects(under: "\(build)/out/Intermediates.noindex")
            guard !objects.isEmpty else {
                throw .configuration("no release object files under \(build)/out/Intermediates.noindex: run swift build -c release first")
            }
            let graph: `Object Code`.Graph
            do throws(`Object Code`.Error) {
                graph = try `Object Code`.Graph(reading: objects)
            } catch {
                throw .filesystem("cannot read the object files: \(error)")
            }
            let built = try Rule.Application.Allocations.built(at: root, objects: objects.map(\.label))
            let verdicts = `Object Code`.Hop.verdicts(of: graph)
            var counts: [Swift.String: Count] = [:]
            var listed: [(name: Swift.String, lines: [Swift.String])] = []
            for (function, verdict) in zip(graph.functions, verdicts)
            where Rule.Application.Allocations.isOwnSwift(function.name) {
                let folder = Rule.Application.Allocations.package(of: function.object)
                let owner = folder == built ? package : folder
                var count = counts[owner] ?? Count()
                count.functions += 1
                switch verdict {
                case .switches(let calls):
                    count.switches += 1
                    if owner == package {
                        let places = Swift.Set(
                            calls.compactMap { call in
                                call.line.map { Rule.Application.Allocations.Place(file: $0.file, line: $0.line) }
                            }
                        )
                        listed.append((function.name, places.sorted().map { "\($0.file):\($0.line)" }))
                    }

                case .spawns:
                    count.spawns += 1

                case .unknown:
                    count.unknown += 1

                case .clean:
                    break
                }
                counts[owner] = count
            }
            let shown = all ? counts.keys.sorted() : [package]
            for name in shown {
                let count = counts[name] ?? Count()
                let neither = count.functions - count.switches - count.spawns - count.unknown
                if json {
                    print(
                        JSON.object([
                            ("package", .string(name)), ("functions", .number(count.functions)),
                            ("switches", .number(count.switches)), ("spawns", .number(count.spawns)),
                            ("unknown", .number(count.unknown)), ("neither", .number(neither)),
                        ]).serialize()
                    )
                    continue
                }
                print(
                    "\(name): \(count.switches) of \(count.functions) Swift functions can change executor; "
                        + "\(count.spawns) start a task; \(count.unknown) unknown; "
                        + "\(neither) with neither"
                )
            }
            if lines, !json {
                for function in listed.sorted(by: { $0.name < $1.name }) {
                    print(function.name)
                    for line in function.lines { print("    \(line)") }
                }
            }
        }
    }

    extension Rule.Application.Hops {
        static func isCountedSuite(_ text: Swift.String) -> Swift.Bool {
            guard let first = text.split(separator: "\n", omittingEmptySubsequences: true).first else {
                return false
            }
            return first.hasPrefix("#if") && first.contains("!DEBUG") && text.contains(".hops")
        }

        static func line(_ verdict: Rule.Application.Allocations.Verdict) -> Swift.String {
            guard case .noSuite = verdict else { return verdict.line }
            return "fail: no counted hop suite (a test file guarded by `!DEBUG` that reads `.hops`)"
        }
    }
#endif
