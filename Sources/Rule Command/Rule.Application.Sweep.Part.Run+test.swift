import File_System
import JSON
import Process
import Rule_Composition
public import Rule_Model
import Rule_Sweep

extension Rule.Application.Sweep.Part.Run {
    /// One run for each chunk of the repositories still to test, read per test module from its xUnit report; a
    /// repository whose tests failed there, or gave no result, runs again alone, and that run decides. A start of
    /// `swift test` costs about 10 s in a large composition, so one start per repository cost most of a part's test
    /// time; a test that never ends costs only its own chunk.
    mutating func test(fleet: Swift.String, logs: Swift.String) async throws(Rule_Model::Rule.Error) {
        let composed = File.Directory(try Rule.Application.Compose.path("\(work)/composed"))
        // Listing the tests loads every test bundle; a bundle that hangs as it loads ends here, not at the job's limit.
        let listing = try await tool.swift(
            ["test", "--skip-build"] + tool.configurationArguments + ["--list-tests"],
            in: composed,
            log: "\(logs)/list.txt",
            timeout: .seconds(command.listing)
        )
        if case .signaled = listing.status {
            notrun("listing the tests did not end within \(command.listing) s")
            return
        }
        let listed = listing.text.split(separator: "\n").map(Swift.String.init)
        let modules = Swift.Set(
            listed.compactMap { line -> Swift.String? in
                let module = line.prefix { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }
                return !module.isEmpty && line.dropFirst(module.count).hasPrefix(".") ? Swift.String(module) : nil
            }
        )
        var map: [(name: Swift.String, modules: [Swift.String])] = []
        for name in plan.tested where !done.contains(name) && !removed.contains(name) {
            if offplatform.contains(name) {
                let platforms = graph[name]?.platforms.joined(separator: ",") ?? ""
                say(name, "excepted", "its .github/metadata.yaml names platforms: \(platforms), not \(platform.hasPrefix("linux") ? "linux" : "apple")")
                continue
            }
            if command.untested.contains(name) {
                say(name, "excepted", "an exception of this platform leaves its tests out")
                continue
            }
            let own = (try? Rule.Application.Sweep.Graph.entries(of: "\(fleet)/\(name)/Tests")) ?? []
            let found = own.sorted().map(Self.c99).filter(modules.contains)
            guard !found.isEmpty else {
                say(name, "green", "it builds; no test of it was found")
                continue
            }
            map.append((name, found))
        }
        var reported: Swift.Set<Swift.String> = []
        var failing: Swift.Set<Swift.String> = []
        var ran: Swift.Set<Swift.String> = []
        var reports: [Swift.String] = []
        var index = 0
        while index < map.count {
            let chunk = Swift.Array(map[index..<Swift.min(index + Swift.max(command.chunk, 1), map.count)])
            let number = index / Swift.max(command.chunk, 1) + 1
            index += chunk.count
            guard remaining > 60 else { break }
            let limit = Swift.min(command.chunkTimeout, remaining)
            let filter = chunk.flatMap(\.modules).joined(separator: "|")
            let xunit = "\(logs)/xunit-\(number).xml"
            let started = Swift.ContinuousClock.now
            let run = try await tool.swift(
                ["test", "--skip-build"] + tool.configurationArguments + ["--filter", "^(\(filter))\\.", "--xunit-output", xunit],
                in: composed,
                log: "\(logs)/test-chunk-\(number).log",
                timeout: .seconds(limit)
            )
            let names = chunk.map(\.name)
            ran.formUnion(names)
            print("chunk \(number): \(chunk.count) repositories, \(run.status) after \((Swift.ContinuousClock.now - started).components.seconds) s")
            // SwiftPM writes XCTest's report at the path and Swift Testing's beside it; both are counted, and the
            // first decides whether the chunk reported.
            let testing = xunit.replacing(".xml", with: "-swift-testing.xml")
            if let report = try? Rule_Model::Rule.Composition.text(at: try Rule.Application.Compose.path(testing)), !report.isEmpty {
                reports.append(report)
            }
            if let report = try? Rule_Model::Rule.Composition.text(at: try Rule.Application.Compose.path(xunit)), !report.isEmpty {
                reports.append(report)
                reported.formUnion(names)
                continue
            }
            if case .exited(code: 0) = run.status { continue }
            // No report (on macOS SwiftPM fails to write it when a test's name holds a `<`, and exits 1): the run's
            // output decides. With no failure in it every test passed; otherwise each repository a failure names, by
            // its path or its test file, runs alone, and every repository of the chunk when no failure names one.
            let signs = ["✘", ": error: ", "Fatal error", "Assertion failed", "Precondition failed", "exited with signal", "crashed"]
            var failures = Rule_Model::Rule.Composition.Log.plain(run.text).split(separator: "\n").filter { line in
                signs.contains { line.contains($0) }
            }
            var timedOut = false
            if case .signaled = run.status {
                timedOut = true
                failures.append("the chunk's run did not end within \(limit) s")
            }
            guard !failures.isEmpty else { continue }
            let named = Self.named(by: failures, among: names, fleet: fleet)
            if !timedOut, !named.isEmpty { failing.formUnion(named) } else { failing.formUnion(names) }
        }
        let xunit = Rule_Model::Rule.Sweep.XUnit(reports: reports)
        for entry in map where !done.contains(entry.name) {
            var total = 0
            var failed = 0
            var missing = false
            var seconds = 0
            for module in entry.modules {
                guard let counted = xunit.modules[module] else {
                    missing = true
                    total += listed.count { $0.hasPrefix("\(module).") }
                    continue
                }
                total += counted.tests
                failed += counted.failed
                seconds = Swift.max(seconds, counted.longest)
            }
            if !missing && failed == 0 {
                say(entry.name, "green", "its tests pass", tests: total, seconds: seconds)
            } else if missing, ran.contains(entry.name), !reported.contains(entry.name), !failing.contains(entry.name) {
                say(entry.name, "green", "its tests pass (its chunk's run, without a report)", tests: total)
            } else if late {
                say(entry.name, "notrun", "the part's time ran out before its tests ran alone")
            } else {
                try await alone(entry.name, modules: entry.modules, in: composed, logs: logs)
            }
        }
    }

    /// The repository's tests in a run of their own; this run decides its state.
    mutating func alone(_ name: Swift.String, modules: [Swift.String], in composed: File.Directory, logs: Swift.String) async throws(Rule_Model::Rule.Error) {
        let started = Swift.ContinuousClock.now
        let run = try await tool.swift(
            ["test", "--skip-build"] + tool.configurationArguments + ["--filter", "^(\(modules.joined(separator: "|")))\\."],
            in: composed,
            log: "\(logs)/test-\(name).log",
            timeout: .seconds(command.alone)
        )
        let count = Rule_Model::Rule.Composition.Log.tests(in: run.text) ?? 0
        let seconds = Swift.Int((Swift.ContinuousClock.now - started).components.seconds)
        print("\(name) alone: \(run.status), \(count) tests, \(seconds) s")
        switch run.status {
        case .exited(code: 0) where !Rule_Model::Rule.Composition.Log.failed(in: run.text):
            say(name, "green", "its tests pass", tests: count, seconds: seconds)

        case .signaled:
            say(name, "red", "a test fails: its tests did not end within \(command.alone) s", tests: count, seconds: seconds)

        default:
            let last = Rule_Model::Rule.Composition.Log.plain(run.text).split(separator: "\n").last.map { Swift.String($0.prefix(400)) } ?? ""
            let first =
                Rule_Model::Rule.Composition.Log.failure(in: run.text).map(Rule.Application.Sweep.Part.shortened)
                ?? "swift test ended with \(run.status): \(last)"
            say(name, "red", "a test fails: \(first)", tests: count, seconds: seconds)
        }
    }

    /// A test target's directory name as its module is named: every character outside letters, digits and `_` is `_`.
    static func c99(_ name: Swift.String) -> Swift.String {
        Swift.String(name.map { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") ? $0 : "_" })
    }

    /// The repositories among `names` that failure lines name: by a path through `fleet/<name>/` or
    /// `packages/<name>/`, or by a test file (` at <file>.swift:<line>`) that one of them holds under `Tests`.
    static func named(by failures: [Swift.Substring], among names: [Swift.String], fleet: Swift.String) -> Swift.Set<Swift.String> {
        var named: Swift.Set<Swift.String> = []
        var files: Swift.Set<Swift.String> = []
        for line in failures {
            for marker in ["/fleet/", "/packages/"] {
                guard let range = line.firstRange(of: marker) else { continue }
                let name = line[range.upperBound...].prefix { $0 != "/" }
                if !name.isEmpty { named.insert(Swift.String(name)) }
            }
            if let range = line.firstRange(of: " at ") {
                let file = line[range.upperBound...].prefix { $0 != ":" }
                if file.hasSuffix(".swift"), !file.contains("/") { files.insert(Swift.String(file)) }
            }
        }
        if !files.isEmpty {
            for name in names where !named.contains(name) {
                guard let path = try? Rule.Application.Compose.path("\(fleet)/\(name)/Tests"), File(path).stat.isDirectory else { continue }
                var holds = false
                try? File.Directory(path).walk.files { file in
                    let last = "\(file.path)".split(separator: "/").last.map(Swift.String.init) ?? ""
                    if files.contains(last) { holds = true }
                    return holds ? .break : .continue
                }
                if holds { named.insert(name) }
            }
        }
        return named.intersection(names)
    }
}
