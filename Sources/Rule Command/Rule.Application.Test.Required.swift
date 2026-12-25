#if Command
    import Compiler
    import Compiler_Symbol_Graph
    import Console
    import Either
    import File_System
    import Git
    import JSON
    import NIST_FIPS_180_4
    import Path
    import Rule
    import Rule_Counted
    import Rule_Index
    import Rule_Required

    extension Rule.Application.Test {
        struct Required {
            let root: Swift.String
            let json: Swift.Bool
            var build: Swift.String = ""
        }
    }

    extension Rule.Application.Test.Required {
        static func here(json: Swift.Bool, build: Swift.String = "") throws(Rule::Rule.Error) -> Self {
            do throws(File.System.Canonical.Error) {
                return .init(root: "\(try File.System.Canonical.resolve("."))", json: json, build: build)
            } catch {
                throw .filesystem("cannot resolve the current directory: \(error)")
            }
        }

        func report() async throws(Rule::Rule.Error) {
            let started = Swift.ContinuousClock.now
            let graphs = build.isEmpty ? try await Rule.Application.Unused.graphs(build: ".build", access: "package") : try await extracted()
            let read = Swift.ContinuousClock.now
            let report = try await compared(graphs, isProduct: try await isProduct())
            let ended = Swift.ContinuousClock.now
            show(report)
            Console.Output.error("rule codes test --required: symbol graph \(read - started), comparison \(ended - read)\n")
        }

        func compared(_ graphs: [Compiler.Symbol.Graph], isProduct: Swift.Bool) async throws(Rule::Rule.Error) -> Rule::Rule.Required.Report {
            let manifest = Rule::Rule.Counted.Manifest(try Rule.Application.Rename.text(at: Rule.Application.Compose.path("\(root)/Package.swift")))
            let targets = manifest.libraries.map { Rule::Rule.Required.Target(name: $0.target, directory: $0.path) }
            var sources: [Swift.String: Swift.String] = [:]
            for target in targets { sources.merge(try texts(under: target.directory.description)) { first, _ in first } }
            var tests = try texts(under: "Tests")
            for directory in try Rule.Application.Sweep.Graph.entries(of: "\(root)/Sources") where directory.hasSuffix("Test Support") {
                tests.merge(try texts(under: "Sources/\(directory)")) { first, _ in first }
            }
            let stores = Self.stores(root: root, build: build)
            let present = try stores.filter { store throws(Rule::Rule.Error) in File(try Rule.Application.Compose.path("\(store)/units")).stat.isDirectory }
            guard !present.isEmpty else { throw .unmeasured("the build wrote no index: none of \(stores.joined(separator: ", ")) is there") }
            var units: [(store: Swift.String, unit: Rule::Rule.Index.Unit)] = []
            for store in present {
                for name in try Rule.Application.Sweep.Graph.entries(of: "\(store)/units").sorted() where !name.contains(".pcm-") {
                    let bytes = try Self.bytes("\(store)/units/\(name)")
                    units.append((store, try Self.parsed(name) { () throws(Rule::Rule.Index.Error) in try .init(parsing: bytes) }))
                }
            }
            let records = try own(units, files: Swift.Set(sources.keys).union(tests.keys), tests: Swift.Set(tests.keys))
            let input = Rule::Rule.Required.Input(
                root: root,
                targets: targets,
                graphs: graphs,
                sources: sources,
                tests: tests,
                records: records,
                isProduct: isProduct
            )
            return .init(input, laws: try await Self.laws(of: input, units: units))
        }

        func extracted() async throws(Rule::Rule.Error) -> [Compiler.Symbol.Graph] {
            let text = try Rule.Application.Rename.text(at: Rule.Application.Compose.path("\(root)/Package.swift"))
            let scratch = build.hasPrefix("/") ? build : "\(root)/\(build)"
            let nested = File(try Rule.Application.Compose.path("\(root)/Tests/Package.swift")).stat.isFile
            let compiled = Rule.Application.Coverage.suites(manifest: text, nested: nested, build: scratch).first?.arguments.last ?? scratch
            let described = try await Rule.Application.Sweep.Lint.run(["swift", "package", "--package-path", root, "--scratch-path", compiled, "describe", "--type", "json"])
            guard described.code == 0 else { throw .unmeasured("swift package describe failed: \(described.err.suffix(400))") }
            let modules = try Self.modules(described: described.out)
            let targets = try await Rule.Application.Fork.Surface.targets(of: root, build: compiled)
            let includes =
                Rule.Application.Fork.Surface.products(in: compiled).flatMap { ["-I", $0] }
                + Rule.Application.Fork.Surface.clang(of: root, build: compiled, targets: targets)
            let written = "\(scratch)/required/graphs"
            Rule.Application.Sweep.remove(written)
            try Rule.Application.Compose.make(written)
            for module in modules {
                let run = try await Rule.Application.Sweep.Lint.run(
                    [
                        "swift", "symbolgraph-extract", "-module-name", module, "-output-dir", written, "-minimum-access-level", "package",
                        "-skip-synthesized-members", "-omit-extension-block-symbols",
                    ] + includes
                )
                guard run.code == 0 else {
                    throw .unmeasured("no symbol graph of \(module) from what \(compiled) holds: \(run.err.suffix(400))")
                }
            }
            return try Rule.Application.Unused.graphs(in: written)
        }

        static func modules(described: Swift.String) throws(Rule::Rule.Error) -> [Swift.String] {
            let package: JSON
            do throws(JSON.Error) {
                package = try JSON.parse(described)
            } catch {
                throw .unmeasured("cannot read what swift package describe printed: \(error)")
            }
            return (package["targets"].array ?? [])
                .filter { Swift.String($0["type"]) == "library" && Swift.String($0["module_type"]) == "SwiftTarget" }
                .map { Swift.String($0["c99name"]) }
                .sorted()
        }

        static func stores(root: Swift.String, build: Swift.String) -> [Swift.String] {
            let own = build.isEmpty ? ".build" : build
            let scratch = own.hasPrefix("/") ? own : "\(root)/\(own)"
            let tests = build.isEmpty ? "\(root)/Tests/.build" : "\(scratch)/tests"
            return ["\(scratch)/out/v5", "\(scratch)/debug/index/store/v5", "\(scratch)/release/index/store/v5", "\(tests)/out/v5"]
        }

        func texts(under directory: Swift.String) throws(Rule::Rule.Error) -> [Swift.String: Swift.String] {
            var texts: [Swift.String: Swift.String] = [:]
            for file in try Rule.Application.Allocations.swiftFiles(under: "\(root)/\(directory)") {
                let relative = Swift.String(file.dropFirst(root.count + 1))
                guard !relative.contains("/.build/") else { continue }
                texts[relative] = try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file))
            }
            return texts
        }

        func own(
            _ units: [(store: Swift.String, unit: Rule::Rule.Index.Unit)],
            files: Swift.Set<Swift.String>,
            tests: Swift.Set<Swift.String>
        ) throws(Rule::Rule.Error) -> [Swift.String: [Rule::Rule.Index.Occurrence]] {
            var chosen: [Swift.String: (isDebug: Swift.Bool, sources: [(store: Swift.String, record: Swift.String)])] = [:]
            for (store, unit) in units {
                guard let path = unit.file?.description, path.hasPrefix(root + "/") else { continue }
                let file = Swift.String(path.dropFirst(root.count + 1))
                guard files.contains(file) else { continue }
                let sources = unit.records.filter { $0.file == unit.file }.map { (store: store, record: $0.record) }
                if let earlier = chosen[file], earlier.isDebug != tests.contains(file) || earlier.isDebug == unit.isDebug { continue }
                chosen[file] = (unit.isDebug, sources)
            }
            var records: [Swift.String: [Rule::Rule.Index.Occurrence]] = [:]
            for (file, choice) in chosen {
                for source in choice.sources { records[file, default: []] += try Self.occurrences(source.record, in: source.store) }
            }
            return records
        }

        func isProduct() async throws(Rule::Rule.Error) -> Swift.Bool {
            let remote = try await Rule.Application.Sweep.Lint.run(["git", "-C", root, "remote", "get-url", "origin"])
            return remote.out.contains("github.com/\(Rule::Rule.products)/") || remote.out.contains("github.com:\(Rule::Rule.products)/")
        }

        static func laws(
            of input: Rule::Rule.Required.Input,
            units: [(store: Swift.String, unit: Rule::Rule.Index.Unit)]
        ) async throws(Rule::Rule.Error) -> Rule::Rule.Required.Laws {
            let functions = try await demangled(input.candidates)
            let named = functions.values.compactMap(Rule::Rule.Required.Suite.init(demangled:)).flatMap(\.constraints)
            let modules = input.modules.union(named.compactMap { $0.split(separator: ".").first.map(Swift.String.init) })
            var read: Swift.Set<Swift.String> = []
            var refinements: [Swift.String: Swift.Set<Swift.String>] = [:]
            var requirements: [Swift.String: Swift.Set<Swift.String>] = [:]
            for (store, unit) in units where modules.contains(unit.module) {
                for source in unit.records where read.insert(source.record).inserted {
                    let occurrences = try occurrences(source.record, in: store)
                    refinements.merge(Rule::Rule.Required.Laws.refinements(in: occurrences)) { $0.union($1) }
                    requirements.merge(Rule::Rule.Required.Laws.requirements(in: occurrences)) { $0.union($1) }
                }
            }
            let names = try await demangled(Swift.Set(refinements.keys))
            return .init(demangled: functions, names: names, refinements: refinements, requirements: requirements)
        }

        static func demangled(_ identifiers: Swift.Set<Swift.String>) async throws(Rule::Rule.Error) -> [Swift.String: Swift.String] {
            var names: [Swift.String: Swift.String] = [:]
            let ordered = identifiers.sorted()
            for start in stride(from: 0, to: ordered.count, by: 200) {
                let chunk = Swift.Array(ordered[start..<Swift.min(start + 200, ordered.count)])
                let output = try await Rule.Application.Sweep.Lint.run(["swift", "demangle", "--compact"] + chunk.map { "$s\($0.dropFirst(2))" })
                let lines = output.out.split(separator: "\n", omittingEmptySubsequences: false)
                guard output.code == 0, lines.count >= chunk.count else {
                    throw .process("swift demangle failed: \(output.err.prefix(400))")
                }
                for (identifier, line) in zip(chunk, lines) { names[identifier] = Swift.String(line) }
            }
            return names
        }

        static func occurrences(_ record: Swift.String, in store: Swift.String) throws(Rule::Rule.Error) -> [Rule::Rule.Index.Occurrence] {
            let path = "\(store)/\(Rule::Rule.Index.path(record: record))"
            let bytes = try bytes(path)
            let parsed: Rule::Rule.Index.Record = try parsed(path) { () throws(Rule::Rule.Index.Error) in try .init(parsing: bytes) }
            return parsed.occurrences
        }

        static func parsed<Value>(
            _ path: Swift.String,
            _ parse: () throws(Rule::Rule.Index.Error) -> Value
        ) throws(Rule::Rule.Error) -> Value {
            do throws(Rule::Rule.Index.Error) {
                return try parse()
            } catch {
                throw .unmeasured("cannot read the index file \(path): \(error)")
            }
        }

        static func bytes(_ path: Swift.String) throws(Rule::Rule.Error) -> [Swift.UInt8] {
            let file = File(try Rule.Application.Compose.path(path))
            do throws(Either<File.System.Read.Full.Error, Never>) {
                return try file.read.full { view in
                    var storage: [Swift.UInt8] = []
                    storage.reserveCapacity(view.count)
                    for index in view.indices { storage.append(Swift.UInt8(bitPattern: view[index])) }
                    return storage
                }
            } catch {
                throw .filesystem("cannot read \(path): \(error)")
            }
        }
    }

    extension Rule.Application.Test.Required {
        func show(_ report: Rule::Rule.Required.Report) {
            for obligation in report.obligations {
                let (state, test): (Swift.String, Rule::Rule.Required.Test?) =
                    switch obligation.state {
                    case .met(let test): ("met", test)
                    case .elsewhere(let test): ("elsewhere", test)
                    case .unmet: ("unmet", nil)
                    }
                if json {
                    print(
                        JSON.object([
                            ("declaration", .string(obligation.declaration)), ("kind", .string(obligation.kind.spelled)), ("state", .string(state)),
                            ("rule", obligation.broken.map { .string($0) } ?? .null),
                            ("file", .string(obligation.file.description)), ("line", .number(obligation.line)), ("place", .string(obligation.place)),
                            ("test", test.map { .string("\($0.file):\($0.line) \($0.name)") } ?? .null),
                        ]).serialize()
                    )
                    continue
                }
                let head = "\(state)\t\(obligation.kind.spelled)\t\(obligation.declaration)\t\(obligation.file):\(obligation.line)"
                switch obligation.state {
                case .met(let test): print("\(head)\tby \"\(test.name)\", \(test.file):\(test.line)")
                case .elsewhere(let test): print("\(head)\tby \"\(test.name)\", \(test.file):\(test.line); it belongs in \"\(obligation.place)\"")
                case .unmet: print("\(head)\t\(obligation.advice)")
                }
            }
            for stray in report.strays {
                if json {
                    print(
                        JSON.object([
                            ("test", .string("\(stray.test.file):\(stray.test.line) \(stray.test.name)")), ("state", .string("stray")),
                            ("rule", .string(Rule::Rule.Required.Stray.broken)),
                            ("source", stray.source.map { .string($0) } ?? .null),
                        ]).serialize()
                    )
                    continue
                }
                let reason = stray.source.map { "refers to nothing that \"\($0)\" declares" } ?? "no source file has this test file's name and folder"
                print("stray\ttest\t\(stray.test.name)\t\(stray.test.file):\(stray.test.line)\t\(reason)")
            }
            if json {
                for test in report.tests {
                    guard let body = test.body else { continue }
                    print(
                        JSON.object([
                            ("state", .string("body")), ("name", .string(test.name)), ("file", .string(test.file.description)), ("line", .number(test.line)),
                            ("body", .string(body.digest.hex)),
                        ]).serialize()
                    )
                }
            }
            let count = report.declarations
            if json {
                print(
                    JSON.object([
                        ("declarations", .number(count.owed)), ("met", .number(count.met)), ("elsewhere", .number(count.elsewhere)),
                        ("unmet", .number(count.unmet)), ("obligations", .number(report.obligations.count)), ("tests", .number(report.tests.count)),
                        ("strays", .number(report.strays.count)),
                    ]).serialize()
                )
            } else {
                print(
                    "\(count.owed) declarations owe a test: \(count.met) met, \(count.elsewhere) met by a test in another file, \(count.unmet) unmet; \(report.strays.count) of \(report.tests.count) tests refer to nothing their source file declares"
                )
            }
        }
    }
#endif
