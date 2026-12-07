import Console
import File_System
import JSON
import Rule_Counted
public import Rule_Model

extension Rule.Application.Allocations {
    /// One library target's counted calls while `--count` builds and runs them.
    struct Counting {
        let library: Rule_Model::Rule.Counted.Manifest.Library
        var plan: Rule_Model::Rule.Counted.Plan
        /// The public calls the target declares: its functions, initializers and computed properties.
        let declared: Swift.Int
        /// The hand-written counted calls under Tests/Allocations/<target>, by path.
        let written: [Swift.String]
        /// The calls the compiler refused, and the calls whose run stopped the test process.
        var refused: [Swift.String] = []
        var stopped: [Swift.String] = []
        /// The count each call made and the count it expected, by the name it printed: a generated call's test, or
        /// the declaration a hand-written call names.
        var counts: [Swift.String: Swift.Int] = [:]
        var expected: [Swift.String: Swift.Int] = [:]
    }

    /// How building and running the scratch package ended.
    enum Settled {
        case ran
        case failed([Swift.String])
    }
}

extension Rule.Application.Allocations.Counting {
    var module: Swift.String { Swift.String(library.target.map { $0.isLetter || $0.isNumber ? $0 : "_" }) }

    var file: Swift.String {
        let test = Rule_Model::Rule.Counted.Scratch.test(library.target)
        return "Tests/\(test)/\(test).swift"
    }

    var suite: Rule_Model::Rule.Counted.Suite {
        .init(module: module, imports: [], plan: plan)
    }

    /// Whether the scratch package builds a test target for it.
    var live: Swift.Bool { !plan.calls.isEmpty || !written.isEmpty }

    /// Each counted call: what it counts, its count, the count it expected, and whether it was written by hand.
    var results: [(call: Swift.String, count: Swift.Int, expected: Swift.Int, byHand: Swift.Bool)] {
        var results: [(call: Swift.String, count: Swift.Int, expected: Swift.Int, byHand: Swift.Bool)] = []
        let generated = Swift.Set(plan.calls.map(\.test))
        for call in plan.calls.sorted(by: { $0.declaration < $1.declaration }) {
            guard let count = counts[call.test] else { continue }
            results.append((call.declaration, count, call.expected, false))
        }
        for (name, count) in counts.sorted(by: { $0.key < $1.key }) where !generated.contains(name) {
            results.append((name, count, expected[name] ?? 0, true))
        }
        return results
    }

    /// Each public declaration no count covers, and why: what the generator could not write and a hand-written
    /// call does not name, what the compiler refused, and what stopped the run.
    var uncounted: [(declaration: Swift.String, reason: Swift.String)] {
        let named = Swift.Set(counts.keys)
        var uncounted = plan.refusals.filter { !named.contains($0.declaration) }.map { ($0.declaration, $0.reason) }
        uncounted += refused.filter { !named.contains($0) }.map { ($0, "the compiler refused its call") }
        uncounted += stopped.filter { !named.contains($0) }.map { ($0, "its call stopped the run") }
        return uncounted
    }
}

extension Rule.Application.Allocations {
    /// Counts the allocations of the package's public calls from outside it: writes their counted suites, and the
    /// hand-written counted calls under Tests/Allocations/<target>, into a scratch package under
    /// `<build>/allocations` that names the package by its GitHub URL, builds it in release, takes out each
    /// generated call the compiler refuses or whose run stops the process, runs it, and prints the count of each
    /// call. 0 when every public call was counted and held, or the package has none; 1 when a count did not hold,
    /// a public declaration was not counted, or the scratch package does not build; 2 when it could not run.
    func counted() async throws(Rule_Model::Rule.Error) -> Swift.Int32 {
        let manifest = Rule_Model::Rule.Counted.Manifest(
            try Rule.Application.Rename.text(at: Rule.Application.Compose.path("Package.swift"))
        )
        guard let package = manifest.name else { throw .configuration("Package.swift names no package") }
        var countings: [Counting] = []
        for library in manifest.libraries {
            var declarations: [Rule_Model::Rule.Counted.Declaration] = []
            var shapes: [Swift.String: Rule_Model::Rule.Counted.Shape] = [:]
            for file in try Self.swiftFiles(under: library.path) {
                let text = try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file))
                declarations += Rule_Model::Rule.Counted.declarations(in: text)
                shapes.merge(Rule_Model::Rule.Counted.shapes(in: text)) { first, _ in first }
            }
            countings.append(
                .init(
                    library: library,
                    plan: Rule_Model::Rule.Counted.plan(declarations, shapes: shapes),
                    declared: declarations.count { $0.kind != .enumCase && !$0.stored },
                    written: try Self.swiftFiles(under: "Tests/Allocations/\(library.target)")
                )
            )
        }
        guard !Self.excepted(countings) else {
            if json {
                print(JSON.object([("package", .string(package)), ("state", .string("excepted")), ("counted", .number(0)), ("over", .number(0)), ("not counted", .number(0))]).serialize())
            } else {
                print("excepted: \(package) has no public call")
            }
            return 0
        }
        let scratch = "\(build)/allocations"
        let settled = try await settle(&countings, package: package, scratch: scratch)
        var counted = 0
        var over = 0
        var uncounted = 0
        for counting in countings {
            let results = counting.results
            let missing = counting.uncounted
            counted += results.count
            uncounted += missing.count
            if !json {
                print(
                    "\(counting.library.target): \(results.count) calls counted (\(results.count { $0.byHand }) by hand), \(missing.count) public declarations not counted"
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
                for (declaration, reason) in missing {
                    print(Self.line(target: counting.library.target, declaration: declaration, reason: reason))
                }
            } else {
                var reasons: [Swift.String: Swift.Int] = [:]
                for (_, reason) in missing { reasons[reason, default: 0] += 1 }
                for (reason, number) in reasons.sorted(by: { ($1.value, $0.key) < ($0.value, $1.key) }) {
                    print("    not counted: \(number) \(reason)")
                }
            }
        }
        let verdict: Swift.String
        switch settled {
        case .failed(let reasons):
            for reason in reasons { Console.Output.error(reason + "\n") }
            verdict = "red"

        case .ran:
            verdict = over == 0 && uncounted == 0 && counted > 0 ? "green" : "red"
        }
        if json {
            print(
                JSON.object([
                    ("package", .string(package)), ("state", .string(verdict)), ("counted", .number(counted)), ("over", .number(over)),
                    ("not counted", .number(uncounted)),
                ]).serialize()
            )
        } else if case .failed = settled {
            print("red: the scratch package does not build or run; the compiler's messages are above")
        } else {
            print(
                verdict == "green"
                    ? "green: \(counted) calls counted in a release build, every count held"
                    : "red: \(counted) calls counted, \(over) over, \(uncounted) public declarations not counted"
            )
        }
        return verdict == "green" ? 0 : 1
    }

    /// Whether the package has no public call and no hand-written counted call, so there is nothing to count.
    static func excepted(_ countings: [Counting]) -> Swift.Bool {
        !countings.contains { $0.declared > 0 || !$0.written.isEmpty }
    }

    /// The `--json` line of one counted call.
    static func line(target: Swift.String, call: Swift.String, count: Swift.Int, expected: Swift.Int, byHand: Swift.Bool) -> Swift.String {
        let holds = expected == 0 ? count == 0 : count <= expected
        return JSON.object([
            ("target", .string(target)), ("call", .string(call)), ("count", .number(count)), ("expected", .number(expected)),
            ("verdict", .string(holds ? "held" : "over")), ("written", .string(byHand ? "by hand" : "generated")),
        ]).serialize()
    }

    /// The `--json` line of one public declaration no count covers.
    static func line(target: Swift.String, declaration: Swift.String, reason: Swift.String) -> Swift.String {
        JSON.object([("target", .string(target)), ("declaration", .string(declaration)), ("reason", .string(reason))]).serialize()
    }

    /// Writes the scratch package and builds and runs it until what is left builds and runs to its end.
    private func settle(_ countings: inout [Counting], package: Swift.String, scratch: Swift.String) async throws(Rule_Model::Rule.Error) -> Settled {
        for _ in 0..<8 {
            let live = countings.filter(\.live)
            guard !live.isEmpty else { return .ran }
            try Self.place(live, package: package, scratch: scratch)
            let build = try await Rule.Application.Sweep.Lint.run([
                "swift", "build", "-c", "release", "--build-tests", "--package-path", scratch,
            ])
            if build.code != 0 {
                var removed = false
                for index in countings.indices where countings[index].live {
                    let name = Self.basename(countings[index].file)
                    let outcome = Rule_Model::Rule.Counted.Outcome.build(build.out + build.err, file: name, suite: countings[index].suite)
                    guard !outcome.failed.isEmpty else { continue }
                    removed = true
                    let values = Swift.Set(countings[index].plan.values.map(\.name)).intersection(outcome.failed)
                    let before = countings[index].plan.calls
                    countings[index].plan = countings[index].plan.removing(values: values, calls: outcome.failed)
                    let kept = Swift.Set(countings[index].plan.calls.map(\.test))
                    countings[index].refused += before.filter { !kept.contains($0.test) }.map(\.declaration)
                }
                guard removed else { return .failed(Rule_Model::Rule.Counted.Outcome.errors(build.err + "\n" + build.out)) }
                continue
            }
            let run = try await Rule.Application.Sweep.Lint.run([
                "SWT_SWIFT_ERROR_BACKTRACING_ENABLED=0", "swift", "test", "-c", "release", "--skip-build",
                "--package-path", scratch,
            ])
            var crashed: Swift.String?
            for index in countings.indices where countings[index].live {
                let outcome = Rule_Model::Rule.Counted.Outcome.run(
                    run.out + run.err,
                    file: Self.basename(countings[index].file),
                    suite: countings[index].suite
                )
                countings[index].counts = outcome.counted
                countings[index].expected = outcome.expected
                if run.code != 0, let stopped = outcome.crashed { crashed = stopped }
            }
            guard let crashed else { return .ran }
            var found = false
            for index in countings.indices where countings[index].plan.calls.contains(where: { $0.test == crashed }) {
                found = true
                countings[index].stopped += countings[index].plan.calls.filter { $0.test == crashed }.map(\.declaration)
                countings[index].plan = countings[index].plan.removing(values: [], calls: [crashed])
            }
            guard found else { return .failed(["the hand-written counted call \"\(crashed)\" stopped the run"]) }
        }
        return .failed(["the counted run did not settle in 8 builds"])
    }

    /// Writes the scratch package's manifest and, for each library, its generated suite and its hand-written
    /// counted calls; test targets left from an earlier package are removed, so one scratch directory can serve
    /// many packages and keep its build.
    private static func place(_ countings: [Counting], package: Swift.String, scratch: Swift.String) throws(Rule_Model::Rule.Error) {
        let libraries = countings.map(\.library)
        let manifest = Rule_Model::Rule.Counted.Scratch.manifest(package: package, libraries: libraries)
        Rule.Application.Sweep.remove("\(scratch)/Tests")
        try Self.create("\(scratch)/Tests")
        try Rule.Application.Rename.write(manifest, to: Rule.Application.Compose.path("\(scratch)/Package.swift"))
        for counting in countings {
            let directory = "\(scratch)/Tests/\(Rule_Model::Rule.Counted.Scratch.test(counting.library.target))"
            try Self.create(directory)
            try Rule.Application.Rename.write(counting.suite.text, to: Rule.Application.Compose.path("\(scratch)/\(counting.file)"))
            for file in counting.written {
                let text = try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file))
                try Rule.Application.Rename.write(text, to: Rule.Application.Compose.path("\(directory)/\(Self.basename(file))"))
            }
        }
    }

    private static func create(_ directory: Swift.String) throws(Rule_Model::Rule.Error) {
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

    /// The Swift files under `directory`, by path.
    static func swiftFiles(under directory: Swift.String) throws(Rule_Model::Rule.Error) -> [Swift.String] {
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
