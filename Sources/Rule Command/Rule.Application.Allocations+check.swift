import Console
import File_System
import Rule

extension Rule.Application.Allocations {
    /// The verdict of `--check` on one package.
    enum Verdict: Swift.Equatable {
        /// The counted suites ran in a release build, and every count held.
        case pass(tests: Swift.Int)
        /// No test file counts named calls in a release build only.
        case noSuite
        /// `swift build -c release --build-tests` failed.
        case buildFails
        /// The counted suites ran, and a count or another expectation failed.
        case testsFail
        /// The run ended with no counted test, so nothing was counted.
        case notRun
    }
}

extension Rule.Application.Allocations.Verdict {
    var line: Swift.String {
        switch self {
        case .pass(let tests): "pass: \(tests) counted tests ran in a release build and held"

        case .noSuite:
            "fail: no counted suite (a test file guarded by `!DEBUG` that calls `Allocation.Count.measure`)"

        case .buildFails: "fail: the release test build fails"
        case .testsFail: "fail: a counted test failed in the release build"
        case .notRun: "fail: no counted test ran in the release build"
        }
    }
}

extension Rule.Application.Allocations {

    /// Whether a test file is a counted suite: it is compiled in release builds only, and it counts allocations with
    /// a counter's `measure`.
    static func isCountedSuite(_ text: Swift.String) -> Swift.Bool {
        guard let first = text.split(separator: "\n", omittingEmptySubsequences: true).first else {
            return false
        }
        return first.hasPrefix("#if") && first.contains("!DEBUG")
            && text.contains("Allocation.Count.measure")
    }

    /// The number of tests that passed, read from `swift test`'s output, where swift-testing writes one line per test.
    static func passed(in output: Swift.String) -> Swift.Int {
        output.split(separator: "\n").count { line in
            line.contains("Test \"") && line.contains("\" passed after")
        }
    }

    /// Builds the package's tests in release, runs its counted suites, and prints the verdict.
    func verdict() async throws(Rule::Rule.Error) -> Verdict {
        try await Self.verdict(suites: Self.countedSuites(under: "Tests", where: Self.isCountedSuite), flags: [])
    }

    /// Builds the package's tests in release with `flags`, runs `suites`, and gives the verdict.
    static func verdict(suites: [Swift.String], flags: [Swift.String]) async throws(Rule::Rule.Error) -> Verdict {
        guard !suites.isEmpty else { return .noSuite }
        let build = try await Rule.Application.Sweep.Lint.run(
            ["swift", "build", "-c", "release", "--build-tests"] + flags
        )
        guard build.code == 0 else {
            Console.Output.error(Rule.Application.Sweep.Lint.first(build.err + build.out) + "\n")
            return .buildFails
        }
        var passed = 0
        for suite in suites {
            let test = try await Rule.Application.Sweep.Lint.run(
                ["SWT_SWIFT_ERROR_BACKTRACING_ENABLED=0", "swift", "test", "-c", "release"] + flags
                    + ["--skip-build", "--filter", suite]
            )
            guard test.code == 0 else { return .testsFail }
            passed += Self.passed(in: test.out + test.err)
        }
        return passed > 0 ? .pass(tests: passed) : .notRun
    }

    /// The names of the suites in the test files under `directory` that `isCounted` accepts: each file's `struct`
    /// that holds the counts.
    static func countedSuites(
        under directory: Swift.String,
        where isCounted: (Swift.String) -> Swift.Bool
    ) throws(Rule::Rule.Error)
        -> [Swift.String]
    {
        let root = try Rule.Application.Compose.path(directory)
        guard File(root).stat.isDirectory else { return [] }
        var paths: [File.Path] = []
        do throws(File.Directory.Walk.Error) {
            try File.Directory(root).walk.files { file in
                if "\(file.path)".hasSuffix(".swift") { paths.append(file.path) }
                return .continue
            }
        } catch {
            throw .filesystem("cannot list \(root): \(error)")
        }
        var suites: Swift.Set<Swift.String> = []
        for path in paths {
            let text: Swift.String
            do throws(Either<File.System.Read.Full.Error, Never>) {
                text = try File(path).read.full { view in
                    Swift.String(
                        decoding: view.indices.map { Swift.UInt8(bitPattern: view[$0]) },
                        as: Swift.UTF8.self
                    )
                }
            } catch {
                throw .filesystem("cannot read \(path): \(error)")
            }
            guard isCounted(text) else { continue }
            suites.insert(suite(in: text) ?? "Performance")
        }
        return suites.sorted()
    }

    /// The name of the first `struct` declared after `@Suite`, which the pilots call `Performance`.
    static func suite(in text: Swift.String) -> Swift.String? {
        guard let marker = text.range(of: "@Suite") else { return nil }
        guard let declaration = text[marker.upperBound...].range(of: "struct ") else { return nil }
        let name = text[declaration.upperBound...].prefix { $0.isLetter || $0.isNumber || $0 == "_" }
        return name.isEmpty ? nil : Swift.String(name)
    }
}
