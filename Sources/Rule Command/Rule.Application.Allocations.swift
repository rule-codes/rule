#if Command
    package import Command
    import Console
    import DWARF
    import File_System
    import Git
    import JSON
    import Object_Code
    import Process
    import Process_Current
    import Product_Macro
    package import Rule
    import Rule_Counted
    internal import Package

    extension Rule.Application {
        @Memberwise
        package struct Allocations: Sendable, Command::Command.`Protocol` {
            package var build: Swift.String = ".build"
            package var lines: Swift.Bool = false
            package var all: Swift.Bool = false
            package var check: Swift.Bool = false
            package var count: Swift.Bool = false
            package var json: Swift.Bool = false
            package var path: Swift.String = ""
            package var limit: Swift.Int = Rule::Rule.Counted.Suite.limit
            package var inventory: Swift.String = ""
            package var baselines: Swift.String = ""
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
                    function gets a closure that captures nothing. A `some P` parameter is a generic parameter that requires P, an `any P` parameter gets \
                    a value of a conforming type, boxed before the count, and an opaque or existential result is \
                    consumed as it is. Hand-written counted calls under \
                    Tests/Allocations/<target>, which the package's manifest does not name, are compiled into that \
                    target's scratch test target, which also takes each Test Support product of the package: each is a file guarded by `#if (os(macOS) || os(Linux)) && !DEBUG` \
                    that extends `Allocations` with tests calling `Self.record("Owner.name(label:)", expected: 0) { \
                    Benchmark.consume(...) }`, and a call it names counts for that declaration. A record names a \
                    declaration by its labels, or by its signature, `Owner.name(label: Int)`, which an overload needs, \
                    with or without backticks; each overload is its own entry, named by its signature, and overloads whose signatures read the same are named with what their where clauses require, `Owner.name(label: E) where S == T`, as the list of declarations not counted prints it. The scratch package \
                    names this one by the GitHub URL of its origin, so it counts the pushed head; with --path <checkout> it reads \
                    that checkout and builds it in edit mode from there, so it counts the checkout as it is, committed or not. \
                    It resolves with the package's SwiftPM mirrors (.swiftpm/configuration/mirrors.json), when it has them, and at the versions of \
                    .swiftpm/configuration/versions.json, a Package.resolved that a sweep of a list writes. \
                    It enables every trait the package declares, and each scratch test target takes the Swift settings of its library target \
                    (all but MemberImportVisibility and those that turn warnings into errors or pass flags); nothing \
                    is written into this package. A hand-written call may count an async declaration: `Self.record` also takes an async \
                    body, which it runs to its end on the counting thread. A call is expected to make no allocation, or at most one when it returns a string or \
                    collection, or a class instance, one more when that collection holds collections, and at most three when it returns a `Mirror`, which the standard library allocates \
                    three times. It builds the scratch package in release, takes out each \
                    generated call the compiler refuses or whose run stops the process, runs it, \
                    ends a run when a call takes longer than --limit seconds (default: 30), takes that call out as timed out and runs again, and prints each \
                    call's count as `held|over<TAB>call<TAB>count<TAB>expected`, then the public declarations not \
                    counted, by reason; when the scratch package does not build it prints the compiler's messages. \
                    The summary line ends with the commit it counted, and with --path whether the checkout has \
                    uncommitted changes. --json prints instead one JSON object per line: one per call (target, call, \
                    count, expected, verdict held or over, written generated or by hand), one per declaration not counted (target, \
                    declaration, reason, and cause: count by hand when no call could be built for it and none is written by \
                    hand, written call failed when its hand-written call gave no count, tool failed when the compiler refused the tool's call, its run \
                    stopped or it printed no count; count by hand when its call timed out, as one that blocks until another thread stops it does), and last the package's state with its totals; each line names the \
                    counted commit, and with --path whether the checkout has uncommitted changes. The totals: calls over, \
                    declarations to count by hand and declarations the tool failed on. The state is red when a call is over \
                    or a hand-written call gave no count (its file does not compile, or it printed no count, timed out or \
                    stopped the run; the compiler's first error or the call is named on standard error), else notrun when the tool failed on declarations, its \
                    scratch package does not build, else green when a call was \
                    counted, and empty when none was. A declaration to count by hand is listed and changes no state. A declaration under `#if os(...)`, `#if canImport(...)` or a custom compilation condition, or under a trait's \
                    condition, which reads every trait as enabled, exists here when the compiler that builds the \
                    scratch package says its condition holds; the package's line counts the \
                    ones that do not as `absent`. The exit status is 0 when green or empty, 1 when red or \
                    notbuilt, and 2 when notrun or when it could not run.

                    In a fork (rule.codes' inventory, --inventory, or a checkout of rule-forks) each call is judged \
                    against the same call of the untouched original at the baseline the inventory states, not against \
                    zero: it is over when the fork allocates more than the original, by any number. The original is \
                    fetched, counted by the same tool with the same calls, hand-written ones included, and its counts \
                    are kept under --baselines for the next run. A call the original lacks, or one that cannot be \
                    counted there, is held as above and named. A call's line then ends with what the original gave, and \
                    its expected number is the original's count.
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
                Command::Command.Option(
                    \.path,
                    name: .long(.literal("path")),
                    placeholder: "checkout",
                    help: .init(abstract: "With --count, count this local checkout, committed or not, in place of the pushed head.")
                )
                Command::Command.Option(
                    \.limit,
                    name: .long(.literal("limit")),
                    placeholder: "seconds",
                    help: .init(abstract: "With --count, the seconds one call may take before it is not counted as timed out (default: 30).")
                )
                Command::Command.Option(
                    \.inventory,
                    name: .long(.literal("inventory")),
                    placeholder: "path",
                    help: .init(abstract: Rule.Inventory.help)
                )
                Command::Command.Option(
                    \.baselines,
                    name: .long(.literal("baselines")),
                    placeholder: "directory",
                    help: .init(abstract: "With --count in a fork, where the original's counts are kept (default: <build>/baselines).")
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
            let built = try Self.built(at: root, objects: objects.map(\.label))
            let verdicts = `Object Code`.Allocation.verdicts(of: graph)
            var counts: [Swift.String: (functions: Swift.Int, allocate: Swift.Int, unknown: Swift.Int)] = [:]
            var listed: [(name: Swift.String, lines: [Swift.String])] = []
            for (function, verdict) in zip(graph.functions, verdicts) where Self.isOwnSwift(function.name) {
                let folder = Self.package(of: function.object)
                let owner = folder == built ? package : folder
                var count = counts[owner] ?? (0, 0, 0)
                count.functions += 1
                switch verdict {
                case .allocates(let calls):
                    count.allocate += 1
                    if owner == package {
                        let places = Swift.Set(calls.compactMap { call in call.line.map { Place(file: $0.file.text, line: $0.line) } })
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
            var (source, countings) = try gathered()
            source.location = try await Self.location(of: source.checkout ?? ".")
            let package = source.package
            guard !Self.empty(countings) else {
                if json {
                    print(
                        JSON.object([
                            ("package", .string(package)), ("state", .string("empty")), ("counted", .number(0)), ("over", .number(0)),
                            ("not counted", .number(0)), ("to count", .number(0)), ("failed", .number(0)),
                        ]).serialize()
                    )
                } else {
                    print("empty: \(package) has no public call")
                }
                return 0
            }
            let scratch = "\(build)/allocations"
            let settled = try await settled(&countings, source: source, scratch: scratch)
            let revision = try await Self.revision(of: source, scratch: scratch)
            let baseline = await baseline(of: countings, source: source)
            var tally = Tally()
            for counting in countings {
                tally.absent += counting.absent.count
                let results = counting.results
                if case .ran = settled { tally.unwritten += counting.failures }
                let missing = counting.uncounted
                tally.counted += results.count
                for (_, reason, _) in missing where reason != Rule::Rule.Counted.Refusal.same {
                    switch Rule::Rule.Counted.Refusal.Cause(reason: reason) {
                    case .hand: tally.hand += 1
                    case .written: tally.written += 1
                    case .tool: tally.failed[reason, default: 0] += 1
                    }
                }
                if !json {
                    print(
                        "\(counting.library.target): \(results.count) calls counted (\(results.count { $0.byHand }) by hand), \(missing.count) public declarations not counted, \(counting.absent.count) not on this platform"
                    )
                }
                for result in results {
                    let original = baseline?.original(of: .init(target: counting.library.target, call: result.call))
                    let holds = Rule::Rule.Counted.Original.holds(count: result.count, expected: result.expected, original: original)
                    if !holds { tally.over += 1 }
                    tally.take(original)
                    if json {
                        print(
                            Self.line(
                                target: counting.library.target,
                                call: result.call,
                                count: result.count,
                                expected: result.expected,
                                byHand: result.byHand,
                                original: original,
                                revision: revision
                            )
                        )
                    } else {
                        var expected = result.expected
                        if case .counted(let before) = original { expected = before }
                        let compared = original.map { "\t\($0.text)" } ?? ""
                        print("    \(holds ? "held" : "over")\t\(result.call)\t\(result.count)\t\(expected)\(compared)")
                    }
                }
                let grown = counting.growth
                if json {
                    for call in grown {
                        print(Self.line(target: counting.library.target, grown: call, revision: revision))
                    }
                    for (declaration, reason) in counting.unmeasured + counting.plan.unsized.map({ ($0.declaration, $0.reason) }) {
                        print(Self.line(target: counting.library.target, unmeasured: declaration, reason: reason, revision: revision))
                    }
                } else if !grown.isEmpty || !counting.unmeasured.isEmpty || !counting.plan.unsized.isEmpty {
                    print(
                        "    growth: \(grown.count) calls counted at \(Rule::Rule.Counted.Growth.size) and \(2 * Rule::Rule.Counted.Growth.size) elements, \(counting.unmeasured.count + counting.plan.unsized.count) not measured"
                    )
                }
                if json {
                    for (declaration, reason, message) in missing {
                        print(Self.line(target: counting.library.target, declaration: declaration, reason: reason, message: message, revision: revision))
                    }
                } else {
                    var reasons: [Swift.String: Swift.Int] = [:]
                    for (_, reason, _) in missing { reasons[reason, default: 0] += 1 }
                    for (reason, number) in reasons.sorted(by: { ($1.value, $0.key) < ($0.value, $1.key) }) {
                        print("    not counted: \(number) \(reason)")
                    }
                }
            }
            switch settled {
            case .failed(let reasons):
                for reason in reasons { Console.Output.error(reason + "\n") }

            case .stopped(let reason):
                Console.Output.error(reason + "\n")

            case .notbuilt(let broken, let reasons):
                Console.Output.error("it depends on \(broken.joined(separator: ", ")), which does not compile\n")
                for reason in reasons { Console.Output.error(reason + "\n") }

            case .ran:
                break
            }
            for failure in tally.unwritten { Console.Output.error(failure + "\n") }
            let verdict = tally.verdict(settled)
            if json {
                print(
                    JSON.object(
                        [
                            ("package", .string(package)), ("state", .string(verdict)), ("counted", .number(tally.counted)),
                            ("over", .number(tally.over)), ("not counted", .number(tally.hand + tally.toolFailed + tally.written)),
                            ("to count", .number(tally.hand)), ("failed", .number(tally.toolFailed)), ("absent", .number(tally.absent)),
                        ] + (baseline.map { [("compared", .string(tally.comparison($0)))] } ?? []) + (revision?.fields ?? [])
                    ).serialize()
                )
            } else {
                let compared = baseline.map { "; \(tally.comparison($0))" } ?? ""
                print(tally.summary(settled, package: package, revision: revision) + compared)
            }
            return verdict == "notrun" ? 2 : verdict == "red" || verdict == "notbuilt" ? 1 : 0
        }

        static func checkout(_ path: Swift.String) throws(Rule::Rule.Error) -> Swift.String? {
            guard !path.isEmpty else { return nil }
            let folder = try Rule.Application.Compose.path(path)
            guard File(folder).stat.isDirectory else { throw .configuration("--path \(path) is not a folder") }
            do throws(File.System.Canonical.Error) {
                return "\(try File.System.Canonical.resolve(folder))"
            } catch {
                throw .filesystem("cannot resolve \(path): \(error)")
            }
        }

        static func location(of directory: Swift.String) async throws(Rule::Rule.Error) -> Swift.String? {
            let remote = try await Rule.Application.Sweep.Lint.run(["git", "-C", directory, "remote", "get-url", "origin"])
            return remote.code == 0 ? Rule::Rule.Counted.Scratch.location(ofRemote: remote.out) : nil
        }

        static func revision(of source: Source, scratch: Swift.String) async throws(Rule::Rule.Error) -> Revision? {
            if let checkout = source.checkout {
                let head = try await Rule.Application.Sweep.Lint.run(["git", "-C", checkout, "rev-parse", "HEAD"])
                guard head.code == 0 else { return nil }
                let status = try await Rule.Application.Sweep.Lint.run(["git", "-C", checkout, "status", "--porcelain"])
                let commit = Swift.String(head.out.filter { !$0.isWhitespace })
                return .init(commit: commit, uncommitted: status.code == 0 ? !status.out.allSatisfy(\.isWhitespace) : nil)
            }
            let resolved = try Rule.Application.Compose.path("\(scratch)/Package.resolved")
            guard File(resolved).stat.isFile else { return nil }
            return Revision.pinned(try Rule.Application.Rename.text(at: resolved), identity: source.identity)
        }

        static func empty(_ countings: [Counting]) -> Swift.Bool {
            !countings.contains { $0.declared > 0 || !$0.written.isEmpty }
        }

        static func line(
            target: Swift.String,
            call: Swift.String,
            count: Swift.Int,
            expected: Swift.Int,
            byHand: Swift.Bool,
            original: Rule::Rule.Counted.Original? = nil,
            revision: Revision? = nil
        ) -> Swift.String {
            let holds = Rule::Rule.Counted.Original.holds(count: count, expected: expected, original: original)
            var limit = expected
            var compared: [(Swift.String, JSON)] = []
            if case .counted(let before) = original {
                limit = before
                compared = [("original", .number(before))]
            } else if let original {
                compared = [("comparison", .string(original.text))]
            }
            return JSON.object(
                [
                    ("target", .string(target)), ("call", .string(call)), ("count", .number(count)), ("expected", .number(limit)),
                    ("verdict", .string(holds ? "held" : "over")), ("written", .string(byHand ? "by hand" : "generated")),
                ] + compared + (revision?.fields ?? [])
            ).serialize()
        }

        static func line(
            target: Swift.String,
            grown: (call: Swift.String, grown: Rule::Rule.Counted.Outcome.Grown),
            revision: Revision? = nil
        ) -> Swift.String {
            JSON.object(
                [
                    ("target", .string(target)), ("growth", .string(grown.call)), ("size", .number(grown.grown.size)),
                    ("small", .number(grown.grown.small.calls)), ("large", .number(grown.grown.large.calls)),
                    ("small bytes", .number(grown.grown.small.bytes)), ("large bytes", .number(grown.grown.large.bytes)),
                ] + (revision?.fields ?? [])
            ).serialize()
        }

        static func line(target: Swift.String, unmeasured: Swift.String, reason: Swift.String, revision: Revision? = nil) -> Swift.String {
            JSON.object(
                [("target", .string(target)), ("unmeasured", .string(unmeasured)), ("reason", .string(reason))] + (revision?.fields ?? [])
            ).serialize()
        }

        static func line(
            target: Swift.String,
            declaration: Swift.String,
            reason: Swift.String,
            message: Swift.String? = nil,
            revision: Revision? = nil
        ) -> Swift.String {
            let cause = "\(Rule::Rule.Counted.Refusal.Cause(reason: reason))"
            var fields: [(Swift.String, JSON)] = [
                ("target", .string(target)), ("declaration", .string(declaration)), ("reason", .string(reason)), ("cause", .string(cause)),
            ]
            if let message { fields.append(("message", .string(message))) }
            return JSON.object(fields + (revision?.fields ?? [])).serialize()
        }

        private func settle(
            _ countings: inout [Counting],
            source: Source,
            scratch: Swift.String
        ) async throws(Rule::Rule.Error) -> Settled {
            let package = source.package
            while true {
                let live = countings.filter(\.live)
                guard !live.isEmpty else { return .ran }
                try Self.place(countings, source: source, scratch: scratch)
                let build = try await Rule.Application.Sweep.Lint.run([
                    "swift", "build", "-c", "release", "--build-tests", "--package-path", scratch,
                ])
                if build.code != 0 {
                    var removed = false
                    for index in countings.indices where countings[index].live {
                        let name = try Self.component(Self.basename(countings[index].file))
                        let outcome = Rule::Rule.Counted.Outcome.build(build.out + build.err, file: name, suite: countings[index].suite)
                        if countings[index].take(unnamed: build.out + "\n" + build.err) || countings[index].take(ambiguous: outcome.ambiguous) {
                            removed = true
                            continue
                        }
                        guard !outcome.failed.isEmpty else { continue }
                        removed = true
                        let values = Swift.Set(countings[index].plan.values.map(\.name)).intersection(outcome.failed)
                        let before = countings[index].plan.calls
                        let growing = countings[index].plan.growth
                        countings[index].plan = countings[index].plan.removing(values: values, calls: outcome.failed)
                        let grown = Swift.Set(countings[index].plan.growth.map(\.test))
                        for call in growing where !grown.contains(call.test) {
                            let message = outcome.messages[call.test] ?? call.uses.lazy.compactMap { outcome.messages[$0] }.first
                            countings[index].unmeasured.append((call.declaration, Rule::Rule.Counted.Refusal.refused(growth: message)))
                        }
                        let kept = Swift.Set(countings[index].plan.calls.map(\.test))
                        for call in before where !kept.contains(call.test) {
                            let message = outcome.messages[call.test] ?? call.uses.lazy.compactMap { outcome.messages[$0] }.first
                            countings[index].refused.append((call.declaration, message ?? "a value it is built from was refused"))
                        }
                    }
                    if !removed {
                        for index in countings.indices where countings[index].live && !countings[index].written.isEmpty {
                            let test = Rule::Rule.Counted.Scratch.test(countings[index].library.target)
                            guard let message = Rule::Rule.Counted.Outcome.written(build.err + "\n" + build.out, test: test) else { continue }
                            removed = true
                            countings[index].written = []
                            countings[index].broken = message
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
                var timedOut: [Swift.String] = []
                var trapped = false
                var byHand: [Swift.String] = []
                for index in countings.indices where countings[index].live {
                    let outcome = Rule::Rule.Counted.Outcome.run(
                        run.out + run.err,
                        file: try Self.component(Self.basename(countings[index].file)),
                        suite: countings[index].suite
                    )
                    countings[index].take(counted: outcome.counted, expected: outcome.expected)
                    countings[index].grown = outcome.grown
                    countings[index].decided = Rule::Rule.Counted.Platform.decided(
                        run.out + run.err,
                        conditions: countings[index].conditions,
                        module: countings[index].module
                    )
                    if run.code != 0, let stopped = outcome.crashed { crashed = stopped }
                    timedOut += outcome.timedOut
                    byHand += countings[index].take(timedOut: outcome.timedOut)
                    if let value = outcome.trapped, countings[index].take(trapped: value) { trapped = true }
                }
                if let call = byHand.first { return .stopped("the hand-written counted call \"\(call)\" timed out") }
                if !timedOut.isEmpty || trapped { continue }
                guard let crashed else { return .ran }
                var found = false
                for index in countings.indices where countings[index].plan.calls.contains(where: { $0.test == crashed }) {
                    found = true
                    countings[index].stopped += countings[index].plan.calls.filter { $0.test == crashed }.map(\.declaration)
                    countings[index].plan = countings[index].plan.removing(values: [], calls: [crashed])
                }
                for index in countings.indices where countings[index].take(stopped: crashed) { found = true }
                guard found else { return .stopped("the hand-written counted call \"\(crashed)\" stopped the run") }
            }
        }

        static func manifest(of countings: [Counting], source: Source) -> Swift.String {
            let live = countings.filter(\.live)
            return Rule::Rule.Counted.Scratch.manifest(
                package: source.package,
                libraries: live.map(\.library),
                traits: source.traits,
                support: source.support,
                location: source.location,
                checkout: source.checkout,
                products: Rule::Rule.Counted.Scratch.products(
                    countings.map(\.library),
                    imported: Swift.Dictionary(
                        live.map { ($0.library.target, $0.modules.union($0.plan.imports)) },
                        uniquingKeysWith: { $0.union($1) }
                    )
                ),
                foreign: Swift.Dictionary(live.map { ($0.library.target, $0.foreign) }, uniquingKeysWith: { first, _ in first })
            )
        }

        static func place(
            _ countings: [Counting],
            source: Source,
            scratch: Swift.String
        ) throws(Rule::Rule.Error) {
            let manifest = Self.manifest(of: countings, source: source)
            Rule.Application.Sweep.remove("\(scratch)/Tests")
            Rule.Application.Sweep.remove("\(scratch)/Package.resolved")
            try Self.create("\(scratch)/Tests")
            try Rule.Application.Rename.write(manifest, to: Rule.Application.Compose.path("\(scratch)/Package.swift"))
            for counting in countings.filter(\.live) {
                let directory = "\(scratch)/Tests/\(Rule::Rule.Counted.Scratch.test(counting.library.target))"
                try Self.create(directory)
                try Rule.Application.Rename.write(counting.suite.text, to: Rule.Application.Compose.path("\(scratch)/\(counting.file)"))
                if !counting.shadowed.isEmpty {
                    try Rule.Application.Rename.write(
                        counting.names,
                        to: Rule.Application.Compose.path("\(directory)/\(Rule::Rule.Counted.Suite.names)")
                    )
                }
                if !counting.conditions.isEmpty {
                    try Rule.Application.Rename.write(
                        Rule::Rule.Counted.Platform.probe(counting.conditions, module: counting.module),
                        to: Rule.Application.Compose.path("\(directory)/Platform.swift")
                    )
                }
                let written = "Tests/Allocations/\(counting.library.target)"
                try Self.copy(counting.written, from: (source.hand ?? source.checkout).map { "\($0)/\(written)" } ?? written, into: directory)
            }
        }

        static func learn(
            _ countings: inout [Counting],
            from checkouts: Swift.String,
            package: Swift.String,
            locations: [Swift.String: Swift.String]
        ) throws(Rule::Rule.Error) {
            let root = try Rule.Application.Compose.path(checkouts)
            guard File(root).stat.isDirectory else { return }
            let folders: [Swift.String]
            do throws(File.Directory.Contents.Error) {
                folders = try File.Directory(root).directories().map { "\($0.path)" }
            } catch {
                throw .filesystem("cannot list \(checkouts): \(error)")
            }
            var modules: [Swift.String: (folder: Swift.String, library: Rule::Rule.Counted.Manifest.Library, traits: [Swift.String])] = [:]
            for folder in folders.sorted() where Self.basename(folder).lowercased() != package.lowercased() {
                let path = try Rule.Application.Compose.path("\(folder)/Package.swift")
                guard File(path).stat.isFile else { continue }
                let manifest = Rule::Rule.Counted.Manifest(try Rule.Application.Rename.text(at: path))
                for library in manifest.libraries {
                    let module = Package::Package.Module(of: library.target).name
                    if modules[module] == nil { modules[module] = (folder, library, manifest.traits) }
                }
            }
            var known: [Swift.String: (types: Rule::Rule.Counted.Types, passed: [Swift.String])] = [:]
            for index in countings.indices {
                var pending = countings[index].imports + countings[index].guarded + countings[index].passed
                var reached: Swift.Set<Swift.String> = []
                while let module = pending.popLast() {
                    guard let found = modules[module], reached.insert(module).inserted else { continue }
                    if known[module] == nil {
                        var types = Rule::Rule.Counted.Types()
                        var passed: [Swift.String] = []
                        for file in try Self.swiftFiles(under: "\(found.folder)/\(found.library.path.description)") {
                            let text = try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file))
                            types.merge(.known(in: text, module: module, traits: Swift.Set(found.traits)))
                            passed += Rule::Rule.Counted.passed(in: text)
                        }
                        known[module] = (types, passed)
                    }
                    pending += known[module]?.passed ?? []
                }
                var more = Rule::Rule.Counted.Types()
                for module in reached.sorted() { more.merge(known[module]?.types ?? .init()) }
                if !more.declarations.isEmpty || !more.conformances.isEmpty { countings[index].replan(knowing: more) }
                countings[index].foreign = countings[index].modules.sorted().compactMap { module in
                    guard let found = modules[module], let location = locations[Self.basename(found.folder).lowercased()] else { return nil }
                    return ("\(found.library.product)", location)
                }
            }
        }

        static func passed(through imports: Swift.Set<Swift.String>, among targets: [Swift.String: [Swift.String]]) -> [Swift.String] {
            let own = Swift.Dictionary(
                targets.map { (Package::Package.Module(of: $0.key).name, $0.value) },
                uniquingKeysWith: { first, _ in first }
            )
            var pending = Swift.Array(imports)
            var reached: Swift.Set<Swift.String> = []
            var passed: Swift.Set<Swift.String> = []
            while let module = pending.popLast() {
                guard let texts = own[module], reached.insert(module).inserted else { continue }
                let shown = texts.flatMap(Rule::Rule.Counted.passed(in:))
                passed.formUnion(shown)
                pending += shown
            }
            return passed.subtracting(own.keys).sorted()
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

        static func mirror(from file: Swift.String, to copy: Swift.String) throws(Rule::Rule.Error) {
            Rule.Application.Sweep.remove(copy)
            let path = try Rule.Application.Compose.path(file)
            guard File(path).stat.isFile else { return }
            try Self.create(copy.split(separator: "/", omittingEmptySubsequences: false).dropLast().joined(separator: "/"))
            try Rule.Application.Rename.write(try Rule.Application.Rename.text(at: path), to: Rule.Application.Compose.path(copy))
        }

        static func create(_ directory: Swift.String) throws(Rule::Rule.Error) {
            let path = try Rule.Application.Compose.path(directory)
            do throws(File.System.Create.Directory.Error) {
                try File.System.Create.Directory.create(at: path, intermediates: .created)
            } catch {
                throw .filesystem("cannot create \(directory): \(error)")
            }
        }

        static func component(_ name: Swift.String) throws(Rule::Rule.Error) -> File.Path.Component {
            do throws(File.Path.Component.Error) { return try File.Path.Component(name) } catch {
                throw .configuration("not a file name: \(name): \(error)")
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

        func gathered() throws(Rule::Rule.Error) -> (source: Source, countings: [Counting]) {
            try gathered(at: try Self.checkout(path), written: nil)
        }

        func gathered(at checkout: Swift.String?, written fork: Swift.String?) throws(Rule::Rule.Error) -> (source: Source, countings: [Counting]) {
            let inside = { (relative: Swift.String) in checkout.map { "\($0)/\(relative)" } ?? relative }
            let manifest = Rule::Rule.Counted.Manifest(
                try Rule.Application.Rename.text(at: Rule.Application.Compose.path(inside("Package.swift")))
            )
            guard let package = manifest.name else { throw .configuration("Package.swift names no package") }
            let traits = manifest.traits
            var texts: [Swift.String: [Swift.String]] = [:]
            for library in manifest.libraries where texts[library.target] == nil {
                texts[library.target] = try Self.swiftFiles(under: inside(library.path.description)).map { file throws(Rule::Rule.Error) in
                    try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file))
                }
            }
            var stated = Rule::Rule.Counted.Types()
            let stating = { (relative: Swift.String) in fork.map { "\($0)/\(relative)" } ?? inside(relative) }
            let values = try Rule.Application.Compose.path(stating(Rule::Rule.Counted.values))
            if File(values).stat.isFile {
                stated.values = Rule::Rule.Counted.values(in: try Rule.Application.Rename.text(at: values))
            }
            for support in manifest.supporting {
                let module = Package::Package.Module(of: support.target).name
                for file in try Self.swiftFiles(under: inside(support.path.description)) {
                    let text = try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file))
                    stated.merge(.known(in: text, module: module, traits: Swift.Set(traits)))
                }
            }
            var countings: [Counting] = []
            for library in manifest.libraries {
                var declarations: [Rule::Rule.Counted.Declaration] = []
                var types = Rule::Rule.Counted.Types()
                var imports: Swift.Set<Swift.String> = []
                var guarded: Swift.Set<Swift.String> = []
                for text in texts[library.target] ?? [] {
                    declarations += Rule::Rule.Counted.declarations(in: text, traits: Swift.Set(traits), flags: true)
                    types.merge(Rule::Rule.Counted.types(in: text))
                    let module = Package::Package.Module(of: library.target).name
                    types.shadowing.merge(Rule::Rule.Counted.Types.shadowing(in: text, module: module)) { first, _ in first }
                    imports.formUnion(Rule::Rule.Counted.imports(in: text))
                    guarded.formUnion(Rule::Rule.Counted.guarded(in: text))
                }
                types.merge(stated)
                for (target, others) in texts.sorted(by: { $0.key < $1.key }) where target != library.target {
                    let module = Package::Package.Module(of: target).name
                    for text in others {
                        types.merge(.known(in: text, module: module, traits: Swift.Set(traits)))
                        types.shadowing.merge(Rule::Rule.Counted.Types.shadowing(in: text, module: module)) { first, _ in first }
                    }
                }
                let written = try Self.swiftFiles(under: stating("Tests/Allocations/\(library.target)"))
                var recorded: Swift.Set<Swift.String> = []
                var modules: Swift.Set<Swift.String> = []
                for file in written {
                    let text = try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file))
                    recorded.formUnion(Rule::Rule.Counted.recorded(in: text))
                    modules.formUnion(Rule::Rule.Counted.written(in: text))
                }
                var counting = Counting(library: library, declarations: declarations, types: types, written: written, recorded: recorded)
                counting.imports = imports.sorted()
                counting.guarded = guarded.subtracting(imports).sorted()
                counting.passed = Self.passed(through: imports.union(guarded), among: texts)
                counting.modules = modules
                counting.limit = limit
                countings.append(counting)
            }
            let read = Source(
                package: package,
                traits: traits,
                support: manifest.support,
                locations: manifest.locations,
                checkout: checkout,
                location: nil,
                hand: fork
            )
            return (read, countings)
        }

        func settled(_ countings: inout [Counting], source: Source, scratch: Swift.String) async throws(Rule::Rule.Error) -> Settled {
            try Self.place(countings, source: source, scratch: scratch)
            let mirrors = Rule.Application.Sweep.Pinned.file
            try Self.mirror(from: source.checkout.map { "\($0)/\(mirrors)" } ?? mirrors, to: "\(scratch)/\(mirrors)")
            let edit = source.checkout.flatMap { checkout in
                source.location.map {
                    Rule::Rule.Counted.Scratch.edit(package: Rule::Rule.Counted.Scratch.identity(of: $0), checkout: checkout, scratch: scratch)
                }
            }
            if let edit { _ = try await Rule.Application.Sweep.Lint.run(edit.unedit) }
            let versions = "\(source.hand ?? source.checkout ?? ".")/\(Rule.Application.Sweep.Pinned.listed)"
            let listed = File(try Rule.Application.Compose.path(versions)).stat.isFile
            if listed { try Self.mirror(from: versions, to: "\(scratch)/\(Rule.Application.Sweep.Pinned.resolved)") }
            _ = try await Rule.Application.Sweep.Lint.run(["swift", "package", listed ? "resolve" : "update", "--package-path", scratch])
            if let edit {
                let edited = try await Rule.Application.Sweep.Lint.run(edit.edit)
                guard edited.code == 0 else {
                    throw .configuration("cannot build \(source.package) from its checkout in the scratch package: \(edited.err)\(edited.out)")
                }
            }
            try Self.learn(&countings, from: "\(scratch)/.build/checkouts", package: source.identity, locations: source.locations)
            return try await settle(&countings, source: source, scratch: scratch)
        }
    }
#endif
