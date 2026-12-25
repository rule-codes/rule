#if Command
    package import Command
    import Compiler
    import Compiler_Symbol_Graph
    import Console
    import File_System
    import JSON
    import Path
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition
    import Rule_Counted
    import Rule_Usage

    extension Rule.Application {
        package struct Unused: Sendable, Command::Command.`Protocol` {
            package var fleet: Swift.String
            package var build: Swift.String
            package var json: Swift.Bool

            package init(fleet: Swift.String = "fleet", build: Swift.String = ".build", json: Swift.Bool = false) {
                self.fleet = fleet
                self.build = build
                self.json = json
            }
        }
    }

    extension Rule.Application.Unused {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "unused",
                abstract: "List the public names of the package's library targets that no other repository of the fleet uses.",
                discussion: """
                    Run it in a package directory. It reads the public symbols of each library target (Test Support \
                    left out) from the symbol graph that `swift package dump-symbol-graph` writes, with every trait \
                    and else with none (rule-codes/Issues#134). Its dependents are the checkouts in --fleet whose \
                    manifests name the package's repository; a name is used when the Swift sources or tests of one \
                    of them spell its word as an identifier, keyword or operator, comments and strings left out. The \
                    word of `unit(as:)` is `unit`; an initializer, a subscript or a result builder's `build…` method is used \
                    through its type's name. It \
                    reports and gates nothing. --json prints instead one JSON object per symbol (module, symbol, kind, \
                    word, state used or unused, dependents that use it), and last the package with its dependents and \
                    totals. The exit status is 0 when it ran, and 2 when it could not run.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.fleet,
                    name: .long(.literal("fleet")),
                    placeholder: "directory",
                    help: .init(abstract: "The directory of the fleet's checkouts, one per repository (default: fleet).")
                )
                Command::Command.Option(
                    \.build,
                    name: .long(.literal("build")),
                    placeholder: "directory",
                    help: .init(abstract: "The build directory (default: .build).")
                )
                Command::Command.Flag(
                    \.json,
                    name: .long(.literal("json")),
                    help: .init(abstract: "Print one JSON object per symbol, and one for the package.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let code: Swift.Int32
            do throws(Rule::Rule.Error) {
                try await report()
                code = 0
            } catch {
                Console.Output.error("rule codes unused: \(error)\n")
                code = 2
            }
            Process.Exit.normal(code)
        }

        private func report() async throws(Rule::Rule.Error) {
            let root: Swift.String
            do throws(File.System.Canonical.Error) {
                root = "\(try File.System.Canonical.resolve("."))"
            } catch {
                throw .filesystem("cannot resolve the current directory: \(error)")
            }
            let manifest = Rule::Rule.Counted.Manifest(
                try Rule.Application.Rename.text(at: Rule.Application.Compose.path("Package.swift"))
            )
            guard let package = manifest.name else { throw .configuration("Package.swift names no package") }
            let graphs = try await Self.graphs(build: build)
            var names: [Rule::Rule.Usage.Name] = []
            for library in manifest.libraries {
                for graph in graphs.sorted(by: { $0.module < $1.module }) {
                    for symbol in graph.declared(in: "\(root)/\(library.path)") {
                        if let name = Rule::Rule.Usage.Name(module: library.target, symbol: symbol) { names.append(name) }
                    }
                }
            }
            let dependents = try await Self.dependents(of: package, in: fleet)
            let uses = Rule::Rule.Usage.uses(of: names, by: dependents)
            let unused = uses.filter(\.unused)
            let words = Swift.Set(uses.map(\.name.word))
            let unusedWords = words.subtracting(uses.filter { !$0.unused }.map(\.name.word))
            if json {
                for use in uses {
                    print(
                        JSON.object([
                            ("module", .string(use.name.module)), ("symbol", .string(use.name.symbol)), ("kind", .string(use.name.kind)),
                            ("word", .string(use.name.word)), ("state", .string(use.unused ? "unused" : "used")),
                            ("dependents", .array(use.dependents.map(JSON.string))),
                        ]).serialize()
                    )
                }
                print(
                    JSON.object([
                        ("package", .string(package)), ("dependents", .array(dependents.map { JSON.string($0.repository) })),
                        ("symbols", .number(uses.count)), ("unused symbols", .number(unused.count)),
                        ("names", .number(words.count)), ("unused names", .number(unusedWords.count)),
                    ]).serialize()
                )
            } else {
                for use in unused { print("unused\t\(use.name.module)\t\(use.name.symbol)\t\(use.name.kind)") }
                print(
                    "\(package): \(unusedWords.count) of \(words.count) public names (\(unused.count) of \(uses.count) symbols) are used by no other repository of the fleet; dependents in \(fleet): \(dependents.count)"
                )
            }
        }

        static func graphs(build: Swift.String, access: Swift.String = "public") async throws(Rule::Rule.Error) -> [Compiler.Symbol.Graph] {
            let dump = ["dump-symbol-graph", "--skip-synthesized-members", "--minimum-access-level", access]
            var output = try await Rule.Application.Sweep.Lint.run(["swift", "package", "--scratch-path", build, "--enable-all-traits"] + dump)
            if output.code != 0 {
                output = try await Rule.Application.Sweep.Lint.run(["swift", "package", "--scratch-path", build] + dump)
            }
            guard output.code == 0 else {
                throw .process("swift package dump-symbol-graph failed: \((output.err + output.out).suffix(800))")
            }
            let marker = "Files written to "
            guard let line = output.out.split(separator: "\n").first(where: { $0.hasPrefix(marker) }) else {
                throw .process("swift package dump-symbol-graph named no directory")
            }
            return try graphs(in: Swift.String(line.dropFirst(marker.count)).filter { $0 != "\r" })
        }

        static func graphs(in directory: Swift.String) throws(Rule::Rule.Error) -> [Compiler.Symbol.Graph] {
            var graphs: [Compiler.Symbol.Graph] = []
            for entry in try Rule.Application.Sweep.Graph.entries(of: directory).sorted() where entry.hasSuffix(".symbols.json") {
                let text = try Rule.Application.Rename.text(at: Rule.Application.Compose.path("\(directory)/\(entry)"))
                do throws(Compiler.Symbol.Graph.Error) {
                    graphs.append(try Compiler.Symbol.Graph(parsing: Swift.Array(text.utf8)))
                } catch {
                    throw .process("\(entry) is no symbol graph: \(error)")
                }
            }
            return graphs
        }

        static func dependents(
            of package: Swift.String,
            in fleet: Swift.String
        ) async throws(Rule::Rule.Error) -> [(repository: Swift.String, words: Swift.Set<Swift.String>)] {
            var dependents: [(repository: Swift.String, words: Swift.Set<Swift.String>)] = []
            for name in try Rule.Application.Sweep.Graph.entries(of: fleet).sorted() where name != package {
                guard File.System.Stat.exists(at: try Rule.Application.Compose.path("\(fleet)/\(name)/Package.swift")) else { continue }
                let node = try Rule.Application.Sweep.Graph.node(name, in: fleet, sha: "", row: nil)
                guard node.dependencies.contains(package) else { continue }
                var words: Swift.Set<Swift.String> = []
                for directory in ["Sources", "Tests"] {
                    for file in try Rule.Application.Allocations.swiftFiles(under: "\(fleet)/\(name)/\(directory)") {
                        words.formUnion(Rule::Rule.Usage.words(in: try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file))))
                    }
                }
                dependents.append((name, words))
            }
            return dependents
        }
    }
#endif
