#if Command
    package import Command
    import Console
    import DWARF
    import File_System
    import JSON
    import Object_Code
    import Process
    import Process_Current
    package import Rule

    extension Rule.Application {
        package struct Hidden: Sendable, Command::Command.`Protocol` {
            package var build: Swift.String
            package var lines: Swift.Bool
            package var all: Swift.Bool
            package var json: Swift.Bool

            package init(
                build: Swift.String = ".build",
                lines: Swift.Bool = false,
                all: Swift.Bool = false,
                json: Swift.Bool = false
            ) {
                self.build = build
                self.lines = lines
                self.all = all
                self.json = json
            }
        }
    }

    extension Rule.Application.Hidden {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "hidden",
                abstract: "Say which Swift functions of a release build read state they are not given.",
                discussion: """
                    Run it in a package directory after `swift build -c release`, on Linux or macOS. It reads every \
                    x86-64 ELF or arm64 Mach-O object file of the release build, the package's and its dependencies', so calls between packages \
                    resolve, and builds nothing. A function has a hidden dependency when it reaches, through any chain \
                    of calls, state that no parameter gives it: a task local (which @Dependency reads), global or \
                    static storage and its once-initialisation, the clock, randomness, the environment of the process, \
                    files, the network or other processes. The verdicts are rule-codes/object-code's Object Code.Hidden. \
                    A global constant that is initialised lazily, or read through its address, counts as global storage, \
                    so the count is an upper bound. The build has the package's default \
                    traits: an integration behind a trait that is not enabled by default is not compiled, and so not \
                    counted. Only the load-bearing code is.

                    For the package of the current directory it prints how many of its Swift functions have a hidden \
                    dependency, how many of them reach each kind of state, how many reach code it cannot see, and how \
                    many are clean; --lines adds each entry, a function of the package where a hidden dependency comes \
                    in (it calls the source itself, refers to global storage, or calls another package's function that \
                    has one), with its kinds and the source lines of those calls; --all prints the count of every \
                    package of the build. --json prints instead one JSON object per package shown: package, functions, \
                    hidden, unknown, clean and the count of each kind under its name; then one per entry of the \
                    package: function (demangled), sources and lines. The exit status is 0, or 2 when the objects \
                    could not be read.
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
                    help: .init(abstract: "List each function where a hidden dependency comes in, with its kinds and lines.")
                )
                Command::Command.Flag(
                    \.all,
                    name: .long(.literal("all")),
                    help: .init(abstract: "Print the count of every package of the build.")
                )
                Command::Command.Flag(
                    \.json,
                    name: .long(.literal("json")),
                    help: .init(abstract: "Print one JSON object per package shown, then one per entry.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let code: Swift.Int32
            do throws(Rule::Rule.Error) {
                try await report()
                code = 0
            } catch {
                Console.Output.error("rule codes hidden: \(error)\n")
                code = 2
            }
            Process.Exit.normal(code)
        }

        private func report() async throws(Rule::Rule.Error) {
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
            let owners = graph.functions.map { function in
                let folder = Rule.Application.Allocations.package(of: function.object)
                return folder == built ? package : folder
            }
            var counts: [Swift.String: Count] = [:]
            var entries: [Entry] = []
            for (index, verdict) in `Object Code`.Hidden.verdicts(of: graph).enumerated()
            where Rule.Application.Allocations.isOwnSwift(graph.functions[index].name) {
                let owner = owners[index]
                var count = counts[owner] ?? Count()
                count.functions += 1
                switch verdict {
                case .hidden(let sources, let calls, let references):
                    count.hidden += 1
                    for source in sources { count.sources[source, default: 0] += 1 }
                    if owner == package, let entry = Self.entry(graph.functions[index], sources: sources, calls: calls, references: references, owners: owners, package: package) {
                        entries.append(entry)
                    }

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
                let clean = count.functions - count.hidden - count.unknown
                if json {
                    print(
                        JSON.object(
                            [
                                ("package", .string(name)), ("functions", .number(count.functions)),
                                ("hidden", .number(count.hidden)), ("unknown", .number(count.unknown)), ("clean", .number(clean)),
                            ]
                                + `Object Code`.Hidden.Source.allCases.map { (source: `Object Code`.Hidden.Source) in
                                    ("\(source)", .number(count.sources[source] ?? 0))
                                }
                        ).serialize()
                    )
                    continue
                }
                let kinds = `Object Code`.Hidden.Source.allCases.compactMap { (source: `Object Code`.Hidden.Source) in
                    (count.sources[source] ?? 0) > 0 ? "\(source) \(count.sources[source] ?? 0)" : nil
                }
                print(
                    "\(name): \(count.hidden) of \(count.functions) Swift functions read state they are not given"
                        + (kinds.isEmpty ? "" : " (\(kinds.joined(separator: ", ")))")
                        + "; \(count.unknown) unknown; \(clean) clean"
                )
            }
            guard json || lines else { return }
            let names = try await Rule.Application.Coverage.demangle(Swift.Array(Swift.Set(entries.map(\.function))))
            for entry in entries.sorted(by: { ($0.lines.first ?? $0.function, $0.function) < ($1.lines.first ?? $1.function, $1.function) }) {
                let function = names[entry.function] ?? entry.function
                if json {
                    print(
                        JSON.object([
                            ("function", .string(function)),
                            ("sources", .array(entry.sources.map(JSON.string))),
                            ("lines", .array(entry.lines.map(JSON.string))),
                        ]).serialize()
                    )
                } else {
                    print("\(function) [\(entry.sources.joined(separator: ", "))]")
                    for line in entry.lines { print("    \(line)") }
                }
            }
        }

        static func entry(
            _ function: `Object Code`.Function,
            sources: Swift.Set<`Object Code`.Hidden.Source>,
            calls: [`Object Code`.Call],
            references: [`Object Code`.Reference],
            owners: [Swift.String],
            package: Swift.String
        ) -> Entry? {
            let entering = calls.filter { call in
                switch call.target {
                case .function(let callee): owners[callee] != package
                case .external: true
                case .indirect: false
                }
            }
            guard !entering.isEmpty || !references.isEmpty else { return nil }
            let places = Swift.Set(
                entering.compactMap { call in call.line.map { Rule.Application.Allocations.Place(file: Self.relative($0.file), line: $0.line) } }
                    + references.compactMap { reference in
                        reference.line.map { Rule.Application.Allocations.Place(file: Self.relative($0.file), line: $0.line) }
                    }
            )
            return Entry(
                function: function.name,
                sources: `Object Code`.Hidden.Source.allCases.filter(sources.contains).map(\.description),
                lines: places.sorted().map { "\($0.file):\($0.line)" }
            )
        }

        static func relative(_ file: DWARF.Line.Path) -> Swift.String {
            guard let range = file.text.ranges(of: "/Sources/").last else { return file.text }
            return "Sources/" + file.text[range.upperBound...]
        }
    }
#endif
