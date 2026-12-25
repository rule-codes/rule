#if Command
    package import Command
    import Console
    import File_System
    import Git
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Counted
    import Rule_Coverage

    extension Rule.Application {
        package struct Coverage: Sendable, Command::Command.`Protocol` {
            package var build: Swift.String
            package var json: Swift.Bool

            package init(build: Swift.String = ".build", json: Swift.Bool = false) {
                self.build = build
                self.json = json
            }
        }
    }

    extension Rule.Application.Coverage {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "coverage",
                abstract: "Say which functions of the package's library targets its tests executed.",
                discussion: """
                    Run it in a package directory. It runs `swift test --enable-code-coverage` in a debug build, and \
                    again for the package of tests at Tests/Package.swift when it is there (a function ran when either \
                    ran it), and \
                    reads the export of llvm-cov that SwiftPM writes (rule-codes/Issues#134), with every trait of the \
                    package enabled, so that code under a trait is measured. For each library target \
                    it prints every function with a coverage record, its file and line, and how often the tests ran \
                    it; a function with no record is not shown (a protocol requirement, a stored property, code the \
                    compiler did not emit). A function in a file under a folder named Generated is printed with --json \
                    and is in neither the verdict nor the totals. What no test can run is an exception, printed with its \
                    reason and in neither the verdict nor the totals; so is the closure the compiler makes for the \
                    right-hand side of ||, && and ??, which is part of the function that holds it, and the closure it makes for ... \
                    in an unbounded slice (x[...]), whose parameter type has no values. The others are a function, property or closure that returns Never, \
                    a function or closure with a Never parameter, what is written inside either, and the message of \
                    precondition, preconditionFailure, fatalError, assert and assertionFailure. Their condition, and \
                    every other autoclosure, is judged. On Linux the tests are linked with a handler that writes the \
                    counters of a process that a trap ends, so what an exit test ran has run, the lines before the trap \
                    included; elsewhere those counters are lost. A public declaration under `#if os(...)` or `#if canImport(...)` whose \
                    condition does not hold where it runs does not exist there: it is printed as an exception, absent \
                    on this platform, and asked of the compiler with `swiftc -typecheck`. The state is green when every \
                    function with a record ran, red when one never ran, when a library target that declares functions \
                    has none measured (its code is under a condition the build did not enable), or when the tests gave \
                    no record while the libraries declare package functions, notbuilt when the tests gave no record \
                    because a package it depends on does not compile, and empty when they declare none. --json prints instead one \
                    JSON object per function (target, function, file, line, count, state executed or never executed), \
                    one per exception (target, function, file, line, reason, state exception), one per declaration \
                    absent on this platform (target, declaration, state absent), and last the \
                    package's state with its totals. The exit status is 0 when green or empty, 1 when red or notbuilt, and 2 \
                    when it could not run.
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
                    \.json,
                    name: .long(.literal("json")),
                    help: .init(abstract: "Print one JSON object per function, per exception, per absent declaration, and for the package.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let code: Swift.Int32
            do throws(Rule::Rule.Error) {
                code = try await measured()
            } catch {
                Console.Output.error("rule codes coverage: \(error)\n")
                code = 2
            }
            Process.Exit.normal(code)
        }

        private func measured() async throws(Rule::Rule.Error) -> Swift.Int32 {
            let root: Swift.String
            do throws(File.System.Canonical.Error) {
                root = "\(try File.System.Canonical.resolve("."))"
            } catch {
                throw .filesystem("cannot resolve the current directory: \(error)")
            }
            let text = try Rule.Application.Rename.text(at: Rule.Application.Compose.path("Package.swift"))
            let manifest = Rule::Rule.Counted.Manifest(text)
            guard let package = manifest.name else { throw .configuration("Package.swift names no package") }
            let libraries = manifest.libraries
            let traits = Swift.Set(manifest.traits)
            var declarations: [Swift.String: [Rule::Rule.Counted.Declaration]] = [:]
            var unrecordable: [Swift.String: Rule::Rule.Coverage.Unrecordable] = [:]
            for library in libraries {
                for file in try Rule.Application.Allocations.swiftFiles(under: library.path.description)
                where !file.split(separator: "/").dropLast().contains("Generated") {
                    let text = try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file))
                    declarations[library.target, default: []] += Rule::Rule.Counted.declarations(in: text, traits: traits)
                    unrecordable[file.hasPrefix("\(root)/") ? Swift.String(file.dropFirst(root.count + 1)) : file] = .init(source: text)
                }
            }
            let absent = try await Self.absent(declarations, scratch: "\(build)/coverage")
            var declared: [Swift.String: Swift.Int] = [:]
            for (target, found) in declarations {
                let gone = Swift.Set(absent[target] ?? [])
                declared[target] = found.count { $0.kind != .enumCase && !$0.stored && !gone.contains($0.spelled) }
            }
            let (exports, failed, output, _) = try await Self.exports(manifest: text, root: root, build: build)
            var functions: [Rule::Rule.Coverage.Function]?
            var lines: [Swift.String: (count: Swift.Int, covered: Swift.Int)] = [:]
            if !exports.isEmpty {
                let export = Rule::Rule.Coverage.Export(exports)
                let directories = try libraries.map { library throws(Rule::Rule.Error) in
                    (target: library.target, directory: "\(root)/\(library.path)")
                }
                var read = export.functions(root: root, libraries: directories)
                lines = export.lines(root: root, libraries: directories)
                let names = try await Self.demangle(read.map(\.mangled))
                let signatures = Rule::Rule.Coverage.Demangling.exceptions(try await Self.demangled(read.map(\.mangled), ["--expand"]))
                for index in read.indices {
                    let function = read[index]
                    read[index].name = names[function.mangled] ?? function.mangled
                    read[index].exception =
                        unrecordable[function.file.description]?.exception(of: read[index]) ?? signatures[function.mangled]
                }
                functions = read
            }
            let broken = functions == nil && failed != 0 ? Rule::Rule.Coverage.State.broken(output, root: root) : []
            let written = functions?.filter { !$0.generated }
            let judged = written?.filter { $0.exception == nil }
            let exceptions = written?.count { $0.exception != nil } ?? 0
            var state = Rule::Rule.Coverage.State(
                functions: written,
                declared: declared,
                broken: broken
            )
            if failed != 0, state == .green { state = .red }
            let never = judged?.count { $0.count == 0 } ?? 0
            let byTarget = Dictionary(grouping: functions ?? [], by: \.target)
            for library in libraries {
                let own = byTarget[library.target] ?? []
                let gone = absent[library.target] ?? []
                if json {
                    for function in own {
                        if let exception = function.exception, !function.generated {
                            print(
                                JSON.object([
                                    ("target", .string(function.target)), ("function", .string(function.name)), ("file", .string(function.file.description)),
                                    ("line", .number(function.line)), ("reason", .string(exception.spelled)), ("state", .string("exception")),
                                ]).serialize()
                            )
                            continue
                        }
                        print(
                            JSON.object([
                                ("target", .string(function.target)), ("function", .string(function.name)), ("file", .string(function.file.description)),
                                ("line", .number(function.line)), ("count", .number(function.count)),
                                ("state", .string(function.count > 0 ? "executed" : "never executed")),
                            ]).serialize()
                        )
                    }
                    for declaration in gone {
                        print(
                            JSON.object([("target", .string(library.target)), ("declaration", .string(declaration)), ("state", .string("absent"))])
                                .serialize()
                        )
                    }
                } else {
                    let line = lines[library.target] ?? (0, 0)
                    let skipped = own.count { $0.generated }
                    let excepted = own.filter { !$0.generated && $0.exception != nil }
                    let own = own.filter { !$0.generated && $0.exception == nil }
                    print(
                        "\(library.target): \(own.count { $0.count > 0 }) of \(own.count) functions executed, \(line.covered) of \(line.count) lines; \(gone.count) public declarations not on this platform; \(skipped) generated functions not judged, \(excepted.count) exceptions"
                    )
                    for function in own where function.count == 0 {
                        print("    never executed\t\(function.name)\t\(function.file):\(function.line)")
                    }
                    for function in excepted {
                        print("    exception\t\(function.name)\t\(function.file):\(function.line)\t\(function.exception?.spelled ?? "")")
                    }
                    for declaration in gone { print("    absent\t\(declaration)") }
                }
            }
            let total = judged?.count ?? 0
            let covered = lines.values.reduce(0) { $0 + $1.covered }
            let count = lines.values.reduce(0) { $0 + $1.count }
            let excused = absent.values.joined().count
            if failed != 0 {
                if !broken.isEmpty { Console.Output.error("it depends on \(broken.joined(separator: ", ")), which does not compile\n") }
                Console.Output.error(
                    functions == nil ? "the tests gave no coverage record (swift test ended with \(failed))\n" : "the tests failed (swift test ended with \(failed))\n"
                )
                let failures = Rule.Application.Sweep.Failures.lines(output)
                for line in failures.isEmpty ? output.split(separator: "\n").suffix(20).map(Swift.String.init) : failures { Console.Output.error(line + "\n") }
            }
            if json {
                print(
                    JSON.object([
                        ("package", .string(package)), ("state", .string(state.spelled)), ("functions", .number(total)),
                        ("executed", .number(total - never)), ("never executed", .number(never)), ("absent", .number(excused)),
                        ("exceptions", .number(exceptions)),
                        ("lines", .number(count)), ("lines executed", .number(covered)), ("tests passed", .bool(failed == 0)),
                    ]).serialize()
                )
            } else {
                switch state {
                case .green:
                    print("green: \(total) functions, every one executed; \(covered) of \(count) lines; \(exceptions) exceptions; \(excused) public declarations are not on this platform")

                case .empty:
                    print("empty: \(package) declares no function")

                case .notbuilt:
                    print("notbuilt: \(package) depends on \(broken.joined(separator: ", ")), which does not compile")

                case .red:
                    let unmeasured = libraries.filter { library in
                        (declared[library.target] ?? 0) > 0 && !(written ?? []).contains { $0.target == library.target }
                    }
                    let none = unmeasured.isEmpty ? "" : "; nothing measured in \(unmeasured.map(\.target).joined(separator: ", "))"
                    print(
                        "red: \(never) of \(total) functions never executed; \(covered) of \(count) lines\(none)\(failed != 0 ? "; the tests failed" : "")"
                    )
                }
            }
            return state == .red || state == .notbuilt ? 1 : 0
        }

        package static func suites(
            manifest: Swift.String,
            nested: Swift.Bool,
            build: Swift.String
        ) -> [(package: Swift.String, arguments: [Swift.String])] {
            var suites: [(package: Swift.String, arguments: [Swift.String])] = []
            if !nested || manifest.contains("testTarget") {
                suites.append((".", ["--scratch-path", build]))
            }
            if nested {
                suites.append(("Tests", ["--package-path", "Tests", "--scratch-path", "\(build)/tests"]))
            }
            return suites
        }

        static func exports(
            manifest: Swift.String,
            root: Swift.String,
            build: Swift.String,
            running: Swift.Bool = true
        ) async throws(Rule::Rule.Error) -> (exports: [JSON], failed: Swift.Int, output: Swift.String, processor: Swift.Duration) {
            let nested = File.System.Stat.exists(at: try Rule.Application.Compose.path("\(root)/Tests/Package.swift"))
            let scratch = build.hasPrefix("/") ? build : "\(root)/\(build)"
            let handler = running ? try await Self.handler(in: scratch) : []
            var exports: [JSON] = []
            var failed = 0
            var output = ""
            var processor = Swift.Duration.zero
            let traits = Rule::Rule.Repository.forked(at: root) ? [] : ["--enable-all-traits"]
            for suite in Self.suites(manifest: manifest, nested: nested, build: scratch) {
                let test = ["env", "-C", root, "swift", "test"] + suite.arguments + traits
                let located = try await Rule.Application.Sweep.Lint.run(test + ["--show-codecov-path"])
                let path = located.out.split(separator: "\n").last.map(Swift.String.init) ?? ""
                if running {
                    if !path.isEmpty { Rule.Application.Sweep.remove(path) }
                    let ended = try await Rule.Application.Break.Timed.run(
                        test + ["--enable-code-coverage"] + handler,
                        times: "\(scratch)/coverage/times"
                    )
                    processor += ended.processor
                    if failed == 0 { failed = ended.code }
                    if ended.code != 0 { output += ended.output + "\n" }
                }
                if !path.isEmpty, File(try Rule.Application.Compose.path(path)).stat.isFile {
                    exports.append(try Self.parse(path))
                }
            }
            return (exports, failed, output, processor)
        }

        static func handler(in build: Swift.String) async throws(Rule::Rule.Error) -> [Swift.String] {
            try Rule.Application.Compose.make("\(build)/coverage")
            #if os(Linux)
                let (source, object) = ("\(build)/coverage/trap.c", "\(build)/coverage/trap.o")
                try Rule.Application.Compose.write(Rule::Rule.Coverage.Trap.source, at: source)
                let compiled = try await Rule.Application.Sweep.Lint.run(["clang", "-c", "-fPIC", source, "-o", object])
                if compiled.code == 0 { return ["-Xlinker", object] }
                Console.Output.error("no handler for traps, so what only an exit test runs reads as never executed: \(compiled.err.prefix(400))\n")
            #endif
            return []
        }

        static func absent(
            _ declarations: [Swift.String: [Rule::Rule.Counted.Declaration]],
            scratch: Swift.String
        ) async throws(Rule::Rule.Error) -> [Swift.String: [Swift.String]] {
            let conditions = Swift.Array(Swift.Set(declarations.values.joined().compactMap(\.condition))).sorted()
            guard !conditions.isEmpty else { return [:] }
            try Rule.Application.Allocations.create(scratch)
            let file = "\(scratch)/Platform.swift"
            try Rule.Application.Rename.write(
                Rule::Rule.Counted.Platform.warnings(conditions, module: "coverage"),
                to: Rule.Application.Compose.path(file)
            )
            let typed = try await Rule.Application.Sweep.Lint.run(["swiftc", "-typecheck", file])
            let decided = Rule::Rule.Counted.Platform.decided(typed.out + typed.err, conditions: conditions, module: "coverage")
            guard decided.count == conditions.count else {
                throw .process("swiftc -typecheck did not decide the platform conditions: \(typed.err.prefix(400))")
            }
            return declarations.mapValues { Rule::Rule.Counted.Platform.absent($0, decided: decided).sorted() }.filter { !$0.value.isEmpty }
        }

        static func parse(_ path: Swift.String) throws(Rule::Rule.Error) -> JSON {
            let text = try Rule.Application.Rename.text(at: Rule.Application.Compose.path(path))
            do throws(JSON.Error) {
                return try JSON.parse(text)
            } catch {
                throw .filesystem("cannot read the coverage export \(path): \(error)")
            }
        }

        static func demangle(_ mangled: [Swift.String]) async throws(Rule::Rule.Error) -> [Swift.String: Swift.String] {
            Rule::Rule.Coverage.Export.demangled(try await demangled(mangled, []))
        }

        static func demangled(_ mangled: [Swift.String], _ flags: [Swift.String]) async throws(Rule::Rule.Error) -> Swift.String {
            var output = ""
            var start = 0
            while start < mangled.count {
                let chunk = Swift.Array(mangled[start..<Swift.min(start + 200, mangled.count)])
                start += chunk.count
                let read = try await Rule.Application.Sweep.Lint.run(["swift", "demangle", "--simplified"] + flags + chunk)
                output += read.out + "\n"
            }
            return output
        }
    }
#endif
