import Console
import File_System
import Rule_Counted
public import Rule_Model

extension Rule.Application.Allocations {
    /// One library target's counted calls while `--count` builds and runs them.
    struct Counting {
        let library: Rule_Model::Rule.Counted.Manifest.Library
        var plan: Rule_Model::Rule.Counted.Plan
        /// The calls the compiler refused, and the calls whose run stopped the test process.
        var refused: [Swift.String] = []
        var stopped: [Swift.String] = []
        /// The count each call made, by test.
        var counts: [Swift.String: Swift.Int] = [:]
    }
}

extension Rule.Application.Allocations.Counting {
    var file: Swift.String {
        let test = Rule_Model::Rule.Counted.Scratch.test(library.target)
        return "Tests/\(test)/\(test).swift"
    }

    var suite: Rule_Model::Rule.Counted.Suite {
        .init(module: Swift.String(library.target.map { $0.isLetter || $0.isNumber ? $0 : "_" }), imports: [], plan: plan)
    }
}

extension Rule.Application.Allocations {
    /// Counts the allocations of the package's public calls from outside it: writes their counted suites into a
    /// scratch package under `<build>/allocations` that names the package by its GitHub URL, builds it in release,
    /// takes out each call the compiler refuses or whose run stops the process, runs it, and prints the count of
    /// each call. 0 when every count held, 1 when one did not or nothing was counted, 2 when it could not run.
    func counted() async throws(Rule_Model::Rule.Error) -> Swift.Int32 {
        let manifest = Rule_Model::Rule.Counted.Manifest(
            try Rule.Application.Rename.text(at: Rule.Application.Compose.path("Package.swift"))
        )
        guard let package = manifest.name else { throw .configuration("Package.swift names no package") }
        var countings: [Counting] = []
        for library in manifest.libraries {
            var declarations: [Rule_Model::Rule.Counted.Declaration] = []
            for file in try Self.swiftFiles(under: library.path) {
                declarations += Rule_Model::Rule.Counted.declarations(
                    in: try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file))
                )
            }
            countings.append(.init(library: library, plan: Rule_Model::Rule.Counted.plan(declarations)))
        }
        let scratch = "\(build)/allocations"
        let settled = try await settle(&countings, package: package, scratch: scratch)
        var held = true
        var counted = 0
        for counting in countings {
            print(
                "\(counting.library.target): \(counting.counts.count) calls counted, \(counting.plan.refusals.count) declarations not written, \(counting.refused.count) calls the compiler refused, \(counting.stopped.count) calls that stopped the run"
            )
            for call in counting.plan.calls.sorted(by: { $0.declaration < $1.declaration }) {
                guard let count = counting.counts[call.test] else { continue }
                let holds = call.expected == 0 ? count == 0 : count <= call.expected
                held = held && holds
                counted += 1
                print("    \(holds ? "held" : "over")\t\(call.declaration)\t\(count)\t\(call.expected)")
            }
            for declaration in counting.stopped { print("    stopped\t\(declaration)") }
            for declaration in counting.refused { print("    refused\t\(declaration)") }
            var reasons: [Swift.String: Swift.Int] = [:]
            for refusal in counting.plan.refusals { reasons[refusal.reason, default: 0] += 1 }
            for (reason, number) in reasons.sorted(by: { ($1.value, $0.key) < ($0.value, $1.key) }) {
                print("    not written: \(number) \(reason)")
            }
        }
        guard settled else { return 2 }
        print(held && counted > 0 ? "pass: \(counted) calls counted in a release build, every count held" : counted == 0 ? "fail: no call was counted" : "fail: a count did not hold")
        return held && counted > 0 ? 0 : 1
    }

    /// Writes the scratch package and builds and runs it until what is left builds and runs to its end; false when
    /// it could not.
    private func settle(_ countings: inout [Counting], package: Swift.String, scratch: Swift.String) async throws(Rule_Model::Rule.Error) -> Swift.Bool {
        for _ in 0..<8 {
            let live = countings.filter { !$0.plan.calls.isEmpty }
            guard !live.isEmpty else { return true }
            try Self.place(live, package: package, scratch: scratch)
            let build = try await Rule.Application.Sweep.Lint.run([
                "swift", "build", "-c", "release", "--build-tests", "--package-path", scratch,
            ])
            if build.code != 0 {
                var removed = false
                for index in countings.indices where !countings[index].plan.calls.isEmpty {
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
                guard removed else {
                    Console.Output.error(Rule.Application.Sweep.Lint.first(build.err + build.out) + "\n")
                    print("fail: the scratch package does not build in release outside its counted calls")
                    return false
                }
                continue
            }
            let run = try await Rule.Application.Sweep.Lint.run([
                "SWT_SWIFT_ERROR_BACKTRACING_ENABLED=0", "swift", "test", "-c", "release", "--skip-build",
                "--package-path", scratch,
            ])
            var stopped = false
            for index in countings.indices where !countings[index].plan.calls.isEmpty {
                let outcome = Rule_Model::Rule.Counted.Outcome.run(
                    run.out + run.err,
                    file: Self.basename(countings[index].file),
                    suite: countings[index].suite
                )
                countings[index].counts = outcome.counted
                guard run.code != 0, let crashed = outcome.crashed else { continue }
                stopped = true
                countings[index].stopped += countings[index].plan.calls.filter { $0.test == crashed }.map(\.declaration)
                countings[index].plan = countings[index].plan.removing(values: [], calls: [crashed])
            }
            if !stopped { return true }
        }
        print("fail: the counted run did not settle in 8 builds")
        return false
    }

    /// Writes the scratch package's manifest and one suite for each library with calls.
    private static func place(_ countings: [Counting], package: Swift.String, scratch: Swift.String) throws(Rule_Model::Rule.Error) {
        let libraries = countings.map(\.library)
        let manifest = Rule_Model::Rule.Counted.Scratch.manifest(package: package, libraries: libraries)
        try Self.create("\(scratch)/Tests")
        try Rule.Application.Rename.write(manifest, to: Rule.Application.Compose.path("\(scratch)/Package.swift"))
        for counting in countings {
            try Self.create("\(scratch)/Tests/\(Rule_Model::Rule.Counted.Scratch.test(counting.library.target))")
            try Rule.Application.Rename.write(counting.suite.text, to: Rule.Application.Compose.path("\(scratch)/\(counting.file)"))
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
