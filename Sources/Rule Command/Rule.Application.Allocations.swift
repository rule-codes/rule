package import Command
import Console
import File_System
import JSON
import Object_Code
import Process
package import Rule
import Rule_Counted

extension Rule.Application {
    package struct Allocations: Sendable, Command::Command.`Protocol` {
        package var build: Swift.String
        package var lines: Swift.Bool
        package var all: Swift.Bool
        package var check: Swift.Bool
        package var count: Swift.Bool
        package var json: Swift.Bool

        package init(
            build: Swift.String = ".build",
            lines: Swift.Bool = false,
            all: Swift.Bool = false,
            check: Swift.Bool = false,
            count: Swift.Bool = false,
            json: Swift.Bool = false
        ) {
            self.build = build
            self.lines = lines
            self.all = all
            self.check = check
            self.count = count
            self.json = json
        }
    }
}

extension Rule.Application.Allocations {
    package static var configuration: Command::Command.Configuration {
        .init(
            name: "allocations",
            abstract: "Say which Swift functions of a release build can reach a heap allocation.",
            discussion: """
                Run it in a package directory after `swift build -c release` on macOS. It reads every arm64 \
                object file of the release build, the package's and its dependencies', so calls between packages \
                resolve, and builds nothing. For the package of the current directory it prints how many of its \
                Swift functions can allocate, how many reach code it cannot see, and how many have no allocation \
                call; --lines adds each function that can allocate with the source lines of those calls, and --all \
                prints the count of every package of the build. The verdicts are rule-codes/object-code's. The exit \
                status is 0, or 2 when the objects could not be read.

                --check is the no-allocations check of a package instead (rule-codes/Issues#113): it finds the \
                counted suites under Tests (a file guarded by `!DEBUG` that calls `Allocation.Count.measure`), \
                builds the tests in release, runs those suites with swift-testing's error backtraces off, and \
                passes when counted tests ran and every count held. Its exit status is 0 on a pass, 1 on a fail \
                (no counted suite, a failed build, a failed count, or no counted test ran) and 2 when it could not \
                run.

                --count counts from outside the package instead (rule-codes/Issues#113, Coen 21:20 UTC): it \
                reads the public declarations of each library target and writes, for each one it can call, a \
                counted test into a scratch package under <build>/allocations. Values are built from literals, \
                the standard library's types (strings, numbers, Bool, Void, optionals, arrays, sets, \
                dictionaries, ranges, Result), cases, static properties and package initializers; a generic \
                parameter is given a standard type that meets its requirements, and a parameter that takes a \
                function gets a closure that captures nothing. Hand-written counted calls under \
                Tests/Allocations/<target>, which the package's manifest does not name, are compiled into that \
                target's scratch test target: each is a file guarded by `#if (os(macOS) || os(Linux)) && !DEBUG` \
                that extends `Allocations` with tests calling `Self.record("Owner.name(label:)", expected: 0) { \
                Benchmark.consume(...) }`, and a call it names counts for that declaration. The scratch package \
                names this one by its GitHub URL, so it counts the pushed head, with every trait this package \
                declares enabled, and each scratch test target takes the Swift settings of its library target \
                (all but MemberImportVisibility and those that turn warnings into errors or pass flags); nothing \
                is written into this package. A hand-written call may count an async declaration: `Self.record` also takes an async \
                body, which it runs to its end on the counting thread. A call is expected to make no allocation, or at most one when it returns a string or \
                collection, or a class instance. It builds the scratch package in release, takes out each \
                generated call the compiler refuses or whose run stops the process, runs it, and prints each \
                call's count as `held|over<TAB>call<TAB>count<TAB>expected`, then the public declarations not \
                counted, by reason; when the scratch package does not build it prints the compiler's messages. \
                --json prints instead one JSON object per line: one per call (target, call, count, expected, \
                verdict held or over, written generated or by hand), one per declaration not counted (target, \
                declaration, reason, and cause: count by hand when no call could be built for it or its \
                hand-written call printed no count, tool failed when the compiler refused the tool's call, its run \
                stopped or it printed no count), and last the package's state with its totals: calls over, \
                declarations to count by hand and declarations the tool failed on. The state is red when a call is \
                over or a declaration is left to count by hand, notrun when the tool failed on declarations or its \
                scratch package does not build, excepted when the package has no public call, or none on the \
                platform of the count, green when every public call that exists on this platform was counted and \
                every count held, and red otherwise. A declaration under `#if os(...)` or `#if canImport(...)`, or under a trait's \
                condition, which reads every trait as enabled, exists here when the compiler that builds the \
                scratch package says its condition holds; the package's line counts the \
                ones that do not as `absent`. The exit status is 0 when green or excepted, 1 when red or \
                notbuilt, and 2 when notrun or when it could not run.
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
                help: .init(abstract: "List each function that can allocate, with the lines of its allocating calls.")
            )
            Command::Command.Flag(
                \.all,
                name: .long(.literal("all")),
                help: .init(abstract: "Print the count of every package of the build.")
            )
            Command::Command.Flag(
                \.check,
                name: .long(.literal("check")),
                help: .init(abstract: "Run the package's counted suites in a release build, and pass when every count held.")
            )
            Command::Command.Flag(
                \.count,
                name: .long(.literal("count")),
                help: .init(abstract: "Count the package's public calls from a scratch package outside it, in release.")
            )
            Command::Command.Flag(
                \.json,
                name: .long(.literal("json")),
                help: .init(abstract: "With --count, print one JSON object per call, per declaration not counted, and for the package.")
            )
        }
    }

    package mutating func run() async throws(Rule::Rule.Error) {
        let code: Swift.Int32
        do throws(Rule::Rule.Error) {
            if count {
                Process.Exit.normal(try await counted())
            }
            if check {
                let verdict = try await verdict()
                print(verdict.line)
                code = if case .pass = verdict { 0 } else { 1 }
                Process.Exit.normal(code)
            }
            try report()
            code = 0
        } catch {
            Console.Output.error("rule codes allocations: \(error)\n")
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
        let objects = try Self.objects(under: "\(build)/out/Intermediates.noindex")
        guard !objects.isEmpty else {
            throw .configuration("no release object files under \(build)/out/Intermediates.noindex: run swift build -c release first")
        }
        let graph: `Object Code`.Graph
        do throws(`Object Code`.Error) {
            graph = try `Object Code`.Graph(reading: objects)
        } catch {
            throw .filesystem("cannot read the object files: \(error)")
        }
        let verdicts = `Object Code`.Allocation.verdicts(of: graph)
        var counts: [Swift.String: (functions: Swift.Int, allocate: Swift.Int, unknown: Swift.Int)] = [:]
        var listed: [(name: Swift.String, lines: [Swift.String])] = []
        for (function, verdict) in zip(graph.functions, verdicts) where Self.isOwnSwift(function.name) {
            let owner = Self.package(of: function.object)
            var count = counts[owner] ?? (0, 0, 0)
            count.functions += 1
            switch verdict {
            case .allocates(let calls):
                count.allocate += 1
                if owner == package {
                    let places = Swift.Set(calls.compactMap { call in call.line.map { Place(file: $0.file, line: $0.line) } })
                    listed.append((function.name, places.sorted().map { "\($0.file):\($0.line)" }))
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
            let count = counts[name] ?? (0, 0, 0)
            print(
                "\(name): \(count.allocate) of \(count.functions) Swift functions can allocate; \(count.unknown) unknown; "
                    + "\(count.functions - count.allocate - count.unknown) with no allocation call found"
            )
        }
        if lines {
            for function in listed.sorted(by: { $0.name < $1.name }) {
                print(function.name)
                for line in function.lines { print("    \(line)") }
            }
        }
    }

    static func isOwnSwift(_ name: Swift.String) -> Swift.Bool {
        let name = name.hasPrefix("_") ? name.dropFirst() : Swift.Substring(name)
        guard name.hasPrefix("$s"), !name.hasPrefix("$ss") else { return false }
        return !name.hasPrefix("$sS") || name.hasPrefix("$sSo")
    }

    static func package(of object: Swift.String) -> Swift.String {
        let parts = object.split(separator: "/")
        guard let index = parts.firstIndex(of: "Intermediates.noindex"), index + 1 < parts.count else { return "" }
        let folder = parts[index + 1]
        return Swift.String(folder.hasSuffix(".build") ? folder.dropLast(6) : folder)
    }

    static func objects(under directory: Swift.String) throws(Rule::Rule.Error) -> [(label: Swift.String, bytes: [Swift.UInt8])] {
        let root = try Rule.Application.Compose.path(directory)
        guard File(root).stat.isDirectory else { return [] }
        var paths: [File.Path] = []
        do throws(File.Directory.Walk.Error) {
            try File.Directory(root).walk.files { file in
                let path = "\(file.path)"
                if path.hasSuffix(".o"), path.contains("/Release/") || path.contains("/Release-linux-") { paths.append(file.path) }
                return .continue
            }
        } catch {
            throw .filesystem("cannot list \(root): \(error)")
        }
        var objects: [(label: Swift.String, bytes: [Swift.UInt8])] = []
        objects.reserveCapacity(paths.count)
        for path in paths.sorted(by: { "\($0)" < "\($1)" }) {
            do throws(Either<File.System.Read.Full.Error, Never>) {
                let bytes = try File(path).read.full { view in
                    var storage: [Swift.UInt8] = []
                    storage.reserveCapacity(view.count)
                    for index in view.indices { storage.append(Swift.UInt8(bitPattern: view[index])) }
                    return storage
                }
                objects.append(("\(path)", bytes))
            } catch {
                throw .filesystem("cannot read \(path): \(error)")
            }
        }
        return objects
    }
}

extension Rule.Application.Allocations {
    func counted() async throws(Rule::Rule.Error) -> Swift.Int32 {
        let manifest = Rule::Rule.Counted.Manifest(
            try Rule.Application.Rename.text(at: Rule.Application.Compose.path("Package.swift"))
        )
        guard let package = manifest.name else { throw .configuration("Package.swift names no package") }
        let traits = manifest.traits
        var countings: [Counting] = []
        for library in manifest.libraries {
            var declarations: [Rule::Rule.Counted.Declaration] = []
            var types = Rule::Rule.Counted.Types()
            var imports: Swift.Set<Swift.String> = []
            for file in try Self.swiftFiles(under: library.path) {
                let text = try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file))
                declarations += Rule::Rule.Counted.declarations(in: text, traits: Swift.Set(traits))
                types.merge(Rule::Rule.Counted.types(in: text))
                imports.formUnion(Rule::Rule.Counted.imports(in: text))
            }
            let written = try Self.swiftFiles(under: "Tests/Allocations/\(library.target)")
            var recorded: Swift.Set<Swift.String> = []
            for file in written {
                recorded.formUnion(Rule::Rule.Counted.recorded(in: try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file))))
            }
            var plan = Rule::Rule.Counted.plan(declarations, types: types)
            let byHand = plan.calls.filter { recorded.contains($0.declaration) }
            plan = plan.removing(values: [], calls: Swift.Set(byHand.map(\.test)))
            var counting = Counting(
                library: library,
                plan: plan,
                declared: declarations.count { $0.kind != .enumCase && !$0.stored },
                written: written
            )
            counting.imports = imports.sorted()
            counting.declarations = declarations
            counting.byHand = Swift.Array(Swift.Set(byHand.map(\.declaration))).sorted()
            countings.append(counting)
        }
        guard !Self.excepted(countings) else {
            if json {
                print(
                    JSON.object([
                        ("package", .string(package)), ("state", .string("excepted")), ("counted", .number(0)), ("over", .number(0)),
                        ("not counted", .number(0)), ("to count", .number(0)), ("failed", .number(0)),
                    ]).serialize()
                )
            } else {
                print("excepted: \(package) has no public call")
            }
            return 0
        }
        let scratch = "\(build)/allocations"
        let settled = try await settle(&countings, package: package, traits: traits, scratch: scratch)
        var counted = 0
        var over = 0
        var hand: [Swift.String] = []
        var failed: [Swift.String: Swift.Int] = [:]
        var absent = 0
        for counting in countings {
            absent += counting.absent.count
            let results = counting.results
            let missing = counting.uncounted
            counted += results.count
            for (declaration, reason, _) in missing where reason != Rule::Rule.Counted.Refusal.same {
                switch Rule::Rule.Counted.Refusal.Cause(reason: reason) {
                case .hand: hand.append(declaration)
                case .tool: failed[reason, default: 0] += 1
                }
            }
            if !json {
                print(
                    "\(counting.library.target): \(results.count) calls counted (\(results.count { $0.byHand }) by hand), \(missing.count) public declarations not counted, \(counting.absent.count) not on this platform"
                )
            }
            for result in results {
                let holds = result.expected == 0 ? result.count == 0 : result.count <= result.expected
                if !holds { over += 1 }
                if json {
                    print(Self.line(target: counting.library.target, call: result.call, count: result.count, expected: result.expected, byHand: result.byHand))
                } else {
                    print("    \(holds ? "held" : "over")\t\(result.call)\t\(result.count)\t\(result.expected)")
                }
            }
            if json {
                for (declaration, reason, message) in missing {
                    print(Self.line(target: counting.library.target, declaration: declaration, reason: reason, message: message))
                }
            } else {
                var reasons: [Swift.String: Swift.Int] = [:]
                for (_, reason, _) in missing { reasons[reason, default: 0] += 1 }
                for (reason, number) in reasons.sorted(by: { ($1.value, $0.key) < ($0.value, $1.key) }) {
                    print("    not counted: \(number) \(reason)")
                }
            }
        }
        let toolFailed = failed.values.reduce(0, +)
        let verdict: Swift.String
        switch settled {
        case .failed(let reasons):
            for reason in reasons { Console.Output.error(reason + "\n") }
            verdict = "notrun"

        case .stopped(let reason):
            Console.Output.error(reason + "\n")
            verdict = "red"

        case .notbuilt(let broken, let reasons):
            Console.Output.error("it depends on \(broken.joined(separator: ", ")), which does not compile\n")
            for reason in reasons { Console.Output.error(reason + "\n") }
            verdict = "notbuilt"

        case .ran:
            verdict = "\(Rule::Rule.Counted.State(counted: counted, over: over, hand: hand.count, failed: toolFailed, absent: absent))"
        }
        if json {
            print(
                JSON.object([
                    ("package", .string(package)), ("state", .string(verdict)), ("counted", .number(counted)), ("over", .number(over)),
                    ("not counted", .number(hand.count + toolFailed)), ("to count", .number(hand.count)), ("failed", .number(toolFailed)),
                    ("absent", .number(absent)),
                ]).serialize()
            )
        } else if case .failed = settled {
            print("notrun: the scratch package does not build or run; the compiler's messages are above")
        } else if case .stopped(let reason) = settled {
            print("red: \(reason)")
        } else if case .notbuilt(let broken, _) = settled {
            print("notbuilt: \(package) depends on \(broken.joined(separator: ", ")), which does not compile")
        } else {
            switch verdict {
            case "green":
                print("green: \(counted) calls counted in a release build, every count held; \(absent) public declarations are not on this platform")

            case "excepted":
                print("excepted: \(package) has no public call on this platform; \(absent) public declarations are on others")

            case "notrun":
                let reasons = failed.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
                print("notrun: the tool failed on \(toolFailed) public declarations (\(reasons)); \(counted) calls counted, none over")

            default:
                print("red: \(counted) calls counted, \(over) over, \(hand.count) public declarations to count by hand, \(toolFailed) the tool failed on")
            }
        }
        return verdict == "notrun" ? 2 : verdict == "red" || verdict == "notbuilt" ? 1 : 0
    }

    static func excepted(_ countings: [Counting]) -> Swift.Bool {
        !countings.contains { $0.declared > 0 || !$0.written.isEmpty }
    }

    static func line(target: Swift.String, call: Swift.String, count: Swift.Int, expected: Swift.Int, byHand: Swift.Bool) -> Swift.String {
        let holds = expected == 0 ? count == 0 : count <= expected
        return JSON.object([
            ("target", .string(target)), ("call", .string(call)), ("count", .number(count)), ("expected", .number(expected)),
            ("verdict", .string(holds ? "held" : "over")), ("written", .string(byHand ? "by hand" : "generated")),
        ]).serialize()
    }

    static func line(target: Swift.String, declaration: Swift.String, reason: Swift.String, message: Swift.String? = nil) -> Swift.String {
        let cause = "\(Rule::Rule.Counted.Refusal.Cause(reason: reason))"
        var fields: [(Swift.String, JSON)] = [
            ("target", .string(target)), ("declaration", .string(declaration)), ("reason", .string(reason)), ("cause", .string(cause)),
        ]
        if let message { fields.append(("message", .string(message))) }
        return JSON.object(fields).serialize()
    }

    private func settle(
        _ countings: inout [Counting],
        package: Swift.String,
        traits: [Swift.String],
        scratch: Swift.String
    ) async throws(Rule::Rule.Error) -> Settled {
        var updated = false
        while true {
            let live = countings.filter(\.live)
            guard !live.isEmpty else { return .ran }
            try Self.place(live, package: package, traits: traits, scratch: scratch)
            if !updated {
                updated = true
                _ = try await Rule.Application.Sweep.Lint.run(["swift", "package", "update", "--package-path", scratch])
            }
            let build = try await Rule.Application.Sweep.Lint.run([
                "swift", "build", "-c", "release", "--build-tests", "--package-path", scratch,
            ])
            if build.code != 0 {
                var removed = false
                for index in countings.indices where countings[index].live {
                    let name = Self.basename(countings[index].file)
                    let outcome = Rule::Rule.Counted.Outcome.build(build.out + build.err, file: name, suite: countings[index].suite)
                    guard !outcome.failed.isEmpty else { continue }
                    removed = true
                    let values = Swift.Set(countings[index].plan.values.map(\.name)).intersection(outcome.failed)
                    let before = countings[index].plan.calls
                    countings[index].plan = countings[index].plan.removing(values: values, calls: outcome.failed)
                    let kept = Swift.Set(countings[index].plan.calls.map(\.test))
                    for call in before where !kept.contains(call.test) {
                        let message = outcome.messages[call.test] ?? call.uses.lazy.compactMap { outcome.messages[$0] }.first
                        countings[index].refused.append((call.declaration, message ?? "a value it is built from was refused"))
                    }
                }
                guard removed else {
                    let errors = Rule::Rule.Counted.Outcome.errors(build.err + "\n" + build.out)
                    let broken = Rule::Rule.Counted.Outcome.dependencies(build.err + "\n" + build.out, package: package)
                    return broken.isEmpty ? .failed(errors) : .notbuilt(broken, errors)
                }
                continue
            }
            let run = try await Rule.Application.Sweep.Lint.run([
                "SWT_SWIFT_ERROR_BACKTRACING_ENABLED=0", "swift", "test", "-c", "release", "--skip-build",
                "--package-path", scratch,
            ])
            var crashed: Swift.String?
            for index in countings.indices where countings[index].live {
                let outcome = Rule::Rule.Counted.Outcome.run(
                    run.out + run.err,
                    file: Self.basename(countings[index].file),
                    suite: countings[index].suite
                )
                countings[index].counts = outcome.counted
                countings[index].expected = outcome.expected
                countings[index].decided = Rule::Rule.Counted.Platform.decided(
                    run.out + run.err,
                    conditions: countings[index].conditions,
                    module: countings[index].module
                )
                if run.code != 0, let stopped = outcome.crashed { crashed = stopped }
            }
            guard let crashed else { return .ran }
            var found = false
            for index in countings.indices where countings[index].plan.calls.contains(where: { $0.test == crashed }) {
                found = true
                countings[index].stopped += countings[index].plan.calls.filter { $0.test == crashed }.map(\.declaration)
                countings[index].plan = countings[index].plan.removing(values: [], calls: [crashed])
            }
            guard found else { return .stopped("the hand-written counted call \"\(crashed)\" stopped the run") }
        }
    }

    static func place(
        _ countings: [Counting],
        package: Swift.String,
        traits: [Swift.String],
        scratch: Swift.String
    ) throws(Rule::Rule.Error) {
        let libraries = countings.map(\.library)
        let manifest = Rule::Rule.Counted.Scratch.manifest(package: package, libraries: libraries, traits: traits)
        Rule.Application.Sweep.remove("\(scratch)/Tests")
        Rule.Application.Sweep.remove("\(scratch)/Package.resolved")
        try Self.create("\(scratch)/Tests")
        try Rule.Application.Rename.write(manifest, to: Rule.Application.Compose.path("\(scratch)/Package.swift"))
        for counting in countings {
            let directory = "\(scratch)/Tests/\(Rule::Rule.Counted.Scratch.test(counting.library.target))"
            try Self.create(directory)
            try Rule.Application.Rename.write(counting.suite.text, to: Rule.Application.Compose.path("\(scratch)/\(counting.file)"))
            if !counting.conditions.isEmpty {
                try Rule.Application.Rename.write(
                    Rule::Rule.Counted.Platform.probe(counting.conditions, module: counting.module),
                    to: Rule.Application.Compose.path("\(directory)/Platform.swift")
                )
            }
            try Self.copy(counting.written, from: "Tests/Allocations/\(counting.library.target)", into: directory)
        }
    }

    static func copy(_ files: [Swift.String], from root: Swift.String, into directory: Swift.String) throws(Rule::Rule.Error) {
        let prefix = "\(try Rule.Application.Compose.path(root))/"
        for file in files {
            let relative = file.hasPrefix(prefix) ? Swift.String(file.dropFirst(prefix.count)) : Self.basename(file)
            let target = "\(directory)/\(Rule::Rule.Counted.Scratch.written(relative))"
            let folder = target.split(separator: "/", omittingEmptySubsequences: false).dropLast().joined(separator: "/")
            try Self.create(folder)
            let text = try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file))
            try Rule.Application.Rename.write(text, to: Rule.Application.Compose.path(target))
        }
    }

    static func create(_ directory: Swift.String) throws(Rule::Rule.Error) {
        let path = try Rule.Application.Compose.path(directory)
        do throws(File.System.Create.Directory.Error) {
            try File.System.Create.Directory.create(at: path, intermediates: .created)
        } catch {
            throw .filesystem("cannot create \(directory): \(error)")
        }
    }

    static func basename(_ path: Swift.String) -> Swift.String {
        path.split(separator: "/").last.map(Swift.String.init) ?? path
    }

    static func swiftFiles(under directory: Swift.String) throws(Rule::Rule.Error) -> [Swift.String] {
        let root = try Rule.Application.Compose.path(directory)
        guard File(root).stat.isDirectory else { return [] }
        var paths: [Swift.String] = []
        do throws(File.Directory.Walk.Error) {
            try File.Directory(root).walk.files { file in
                let path = "\(file.path)"
                if path.hasSuffix(".swift") { paths.append(path) }
                return .continue
            }
        } catch {
            throw .filesystem("cannot list \(root): \(error)")
        }
        return paths.sorted()
    }
}
