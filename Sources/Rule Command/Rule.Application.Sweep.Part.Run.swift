import File_System
import JSON
import Process
import Rule_Composition
public import Rule_Model
import Rule_Sweep

extension Rule.Application.Sweep.Part {
    /// One run of a part: what it read from the work directory, and the results it has given so far.
    struct Run {
        let command: Rule.Application.Sweep.Part
        let work: Swift.String
        let platform: Swift.String
        let started: Swift.ContinuousClock.Instant
        let end: Swift.ContinuousClock.Instant
        let plan: Rule_Model::Rule.Composition.Plan.Part
        let heads: [Swift.String: Swift.String]
        let graph: [Swift.String: Rule_Model::Rule.Composition.Plan.Node]
        /// The repositories whose `platforms:` leave this platform out.
        let offplatform: Swift.Set<Swift.String>
        /// What runs `swift` and other tools in the composition, with the part's configuration.
        let tool: Rule.Application.Compose
        var results: [JSON] = []
        var done: Swift.Set<Swift.String> = []
        var removed: Swift.Set<Swift.String> = []
        var untested: Swift.Set<Swift.String> = []

        init(_ command: Rule.Application.Sweep.Part) throws(Rule_Model::Rule.Error) {
            self.command = command
            self.started = .now
            self.end = started.advanced(by: .seconds(command.deadline))
            let work = try Rule.Application.Sweep.Part.absolute(command.work)
            self.work = work
            self.platform = command.platform.isEmpty ? Rule.Application.Compose.platformName : command.platform
            let plan = Rule_Model::Rule.Composition.Plan(json: try Rule.Application.Sweep.read("\(work)/plan.json"))
            guard let part = plan.parts.first(where: { $0.id == command.part }) else {
                throw .configuration("plan.json has no part \(command.part)")
            }
            self.plan = part
            self.heads = try Rule.Application.Sweep.heads("\(work)/heads.json")
            var graph: [Swift.String: Rule_Model::Rule.Composition.Plan.Node] = [:]
            for node in try Rule.Application.Sweep.graph("\(work)/graph.json") { graph[node.name] = node }
            self.graph = graph
            let os = platform.hasPrefix("linux") ? "linux" : "apple"
            self.offplatform = Swift.Set(graph.values.filter { !$0.runs(on: os) }.map(\.name))
            self.tool = .init(platform: platform, configuration: command.configuration)
        }

        /// Whether the part's time has run out.
        var late: Swift.Bool { Swift.ContinuousClock.now >= end }

        /// The seconds the part has left, at least 1.
        var remaining: Swift.Int {
            Swift.max(1, Swift.Int((end - .now).components.seconds))
        }

        /// One result, once for each repository the part tests.
        mutating func say(_ name: Swift.String, _ state: Swift.String, _ detail: Swift.String, tests: Swift.Int? = nil, seconds: Swift.Int? = nil) {
            guard !done.contains(name), plan.tested.contains(name) else { return }
            done.insert(name)
            results.append(
                .object([
                    ("name", .string(name)),
                    ("sha", .string(heads[name] ?? "")),
                    ("state", .string(state)),
                    ("detail", .string(detail)),
                    ("part", .string(plan.id)),
                    ("platform", .string(platform)),
                    ("tests", tests.map(JSON.number) ?? .null),
                    ("test_seconds", seconds.map(JSON.number) ?? .null),
                ])
            )
            print("\(state) \(name) \(detail.prefix(200))")
        }

        /// The members of the part that depend on `name`, directly or not.
        func dependents(of name: Swift.String) -> [Swift.String] {
            let members = Swift.Set(plan.members)
            var found: Swift.Set<Swift.String> = []
            var queue = [name]
            while let next = queue.popLast() {
                for member in members where graph[member]?.dependencies.contains(next) == true && !found.contains(member) {
                    found.insert(member)
                    queue.append(member)
                }
            }
            return found.sorted()
        }

        /// The repository leaves the part, with every repository that depends on it.
        mutating func remove(_ name: Swift.String, because reason: Swift.String) {
            removed.insert(name)
            for dependent in dependents(of: name) {
                removed.insert(dependent)
                say(dependent, "notbuilt", "it depends on \(name): \(reason)")
            }
        }

        /// Every repository of the part without a result is not run.
        mutating func notrun(_ reason: Swift.String) {
            for name in plan.tested { say(name, "notrun", reason) }
        }

        /// The whole part: fetch, build, test, and the results written.
        mutating func go() async throws(Rule_Model::Rule.Error) {
            let logs = "\(work)/logs"
            try Rule.Application.Compose.make(logs)
            let version = try await tool.swift(["--version"], in: File.Directory(try Rule.Application.Compose.path(work)), log: "\(logs)/swift.txt")
            let swift = version.text.split(separator: "\n").first { $0.lowercased().contains("swift version") }.map(Swift.String.init) ?? ""
            let toolchain: JSON = .object([("part", .string(plan.id)), ("swift", .string(swift)), ("image", .string(command.image))])
            try Rule.Application.Compose.write(toolchain.serialize() + "\n", at: "\(work)/toolchain-\(plan.id).json")
            let fleet = "\(work)/fleet"
            try Rule.Application.Compose.make(fleet)
            let failed = await Rule.Application.Sweep.fetch(plan.members, heads: heads, into: fleet)
            for failure in failed {
                print("fetch failed: \(failure.name): \(failure.error)")
                say(failure.name, "notrun", "its checkout could not be fetched at the sweep's head")
                remove(failure.name, because: "its checkout could not be fetched")
            }
            do throws(Rule_Model::Rule.Error) {
                let built = try await build(fleet: fleet, logs: logs)
                var timing: [(Swift.String, JSON)] = [("part", .string(plan.id))]
                timing += [("build_seconds", .number(built.seconds)), ("rounds", .number(built.rounds))]
                if built.complete {
                    let tests = Swift.ContinuousClock.now
                    try await test(fleet: fleet, logs: logs)
                    let seconds = Swift.Int((Swift.ContinuousClock.now - tests).components.seconds)
                    print("tests: \(seconds) s")
                    notrun("the part ended before this repository's tests ran")
                    timing.append(("test_seconds", .number(seconds)))
                    let text = JSON.object(timing).serialize() + "\n"
                    try Rule.Application.Compose.write(text, at: "\(work)/timing.json")
                    try Rule.Application.Compose.write(text, at: "\(work)/timing-\(plan.id).json")
                }
            } catch {
                notrun("the part stopped: \(error)")
                try record()
                throw error
            }
            try record()
        }

        /// Writes the results, and a copy named for the part.
        func record() throws(Rule_Model::Rule.Error) {
            let lines = results.map { $0.serialize() + "\n" }.joined()
            try Rule.Application.Compose.write(lines, at: "\(work)/results.jsonl")
            try Rule.Application.Compose.write(lines, at: "\(work)/results-\(plan.id).jsonl")
        }
    }
}

extension Rule.Application.Sweep.Part {
    /// A directory as an absolute path; it is made when it is not there.
    static func absolute(_ text: Swift.String) throws(Rule_Model::Rule.Error) -> Swift.String {
        try Rule.Application.Compose.make(text)
        let path = try Rule.Application.Compose.path(text)
        do throws(File.System.Canonical.Error) {
            return "\(try File.System.Canonical.resolve(path))"
        } catch {
            throw .filesystem("cannot resolve \(text): \(error)")
        }
    }

    /// A detail with the path before a checkout taken out: `…/fleet/` or `…/packages/` and what comes before it
    /// in its word.
    static func shortened(_ text: Swift.String) -> Swift.String {
        for marker in ["/fleet/", "/packages/"] {
            guard let range = text.firstRange(of: marker) else { continue }
            let start = text[..<range.lowerBound].lastIndex { $0 == " " || $0 == ":" }.map { text.index(after: $0) } ?? text.startIndex
            guard text[start] == "/" else { continue }
            return Swift.String(text[..<start]) + Swift.String(text[range.upperBound...])
        }
        return text
    }
}

extension Rule.Application.Sweep.Part.Run {
    /// One run for each chunk of the repositories still to test, read per test module from its xUnit report; a
    /// repository whose tests failed there, or gave no result, runs again alone, and that run decides. A start of
    /// `swift test` costs about 10 s in a large composition, so one start per repository cost most of a part's test
    /// time; a test that never ends costs only its own chunk.
    mutating func test(fleet: Swift.String, logs: Swift.String) async throws(Rule_Model::Rule.Error) {
        let composed = File.Directory(try Rule.Application.Compose.path("\(work)/composed"))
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
            var own: [Swift.String] = []
            do { own = try Rule.Application.Sweep.Graph.entries(of: "\(fleet)/\(name)/Tests") } catch {}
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
            let testing = xunit.replacing(".xml", with: "-swift-testing.xml")
            var report = ""
            do { report = try Rule_Model::Rule.Composition.text(at: try Rule.Application.Compose.path(testing)) } catch {}
            if !report.isEmpty {
                reports.append(report)
            }
            report = ""
            do { report = try Rule_Model::Rule.Composition.text(at: try Rule.Application.Compose.path(xunit)) } catch {}
            if !report.isEmpty {
                reports.append(report)
                reported.formUnion(names)
                continue
            }
            if case .exited(code: 0) = run.status { continue }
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
                let path: File.Path
                do { path = try Rule.Application.Compose.path("\(fleet)/\(name)/Tests") } catch { continue }
                guard File(path).stat.isDirectory else { continue }
                var holds = false
                do {
                    try File.Directory(path).walk.files { file in
                        let last = "\(file.path)".split(separator: "/").last.map(Swift.String.init) ?? ""
                        if files.contains(last) { holds = true }
                        return holds ? .break : .continue
                    }
                } catch {}
                if holds { named.insert(name) }
            }
        }
        return named.intersection(names)
    }
}
