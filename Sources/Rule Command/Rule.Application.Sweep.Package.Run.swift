import Command
import Console
import File_System
import Git
import JSON
import Process
import Rule_Composition
import Rule_Model
import Rule_Sweep

extension Rule.Application.Sweep.Package {
    /// One run of a group.
    struct Run {
        let command: Rule.Application.Sweep.Package
        let work: Swift.String
        let scratch: Swift.String
        let end: Swift.ContinuousClock.Instant
        let plan: Rule_Model::Rule.Composition.Plan.Part
        let heads: [Swift.String: Swift.String]
        let graph: [Swift.String: Rule_Model::Rule.Composition.Plan.Node]
        let tool: Rule.Application.Compose
        var results: [JSON] = []
        var mirrors: Swift.String = ""

        init(_ command: Rule.Application.Sweep.Package) throws(Rule_Model::Rule.Error) {
            self.command = command
            self.end = Swift.ContinuousClock.now.advanced(by: .seconds(command.deadline))
            let work = try Rule.Application.Sweep.Part.absolute(command.work)
            self.work = work
            self.scratch = command.scratch.isEmpty ? "\(work)/scratch" : command.scratch
            let plan = Rule_Model::Rule.Composition.Plan(json: try Rule.Application.Sweep.read("\(work)/plan.json"))
            guard let part = plan.parts.first(where: { $0.id == command.part }) else {
                throw .configuration("plan.json has no group \(command.part)")
            }
            self.plan = part
            self.heads = try Rule.Application.Sweep.heads("\(work)/heads.json")
            var graph: [Swift.String: Rule_Model::Rule.Composition.Plan.Node] = [:]
            for node in try Rule.Application.Sweep.graph("\(work)/graph.json") { graph[node.name] = node }
            self.graph = graph
            self.tool = .init(platform: command.platform)
        }

        mutating func say(_ name: Swift.String, _ state: Swift.String, _ detail: Swift.String, since started: Swift.ContinuousClock.Instant? = nil) {
            let seconds = started.map { Swift.Int((Swift.ContinuousClock.now - $0).components.seconds) }
            results.append(
                .object([
                    ("name", .string(name)),
                    ("sha", .string(heads[name] ?? "")),
                    ("state", .string(state)),
                    ("detail", .string(detail)),
                    ("part", .string(plan.id)),
                    ("platform", .string(command.platform)),
                    ("tests", .null),
                    ("seconds", seconds.map(JSON.number) ?? .null),
                ])
            )
            print("\(state) \(name) \(detail.prefix(200))")
        }

        mutating func go() async throws(Rule_Model::Rule.Error) {
            let started = Swift.ContinuousClock.now
            let logs = "\(work)/logs"
            let fleet = "\(work)/fleet"
            try Rule.Application.Compose.make(logs)
            try Rule.Application.Compose.make(fleet)
            let version = try await tool.swift(["--version"], in: File.Directory(try Rule.Application.Compose.path(work)), log: "\(logs)/swift.txt")
            let swift = version.text.split(separator: "\n").first { $0.lowercased().contains("swift version") }.map(Swift.String.init) ?? ""
            let toolchain: JSON = .object([("part", .string(plan.id)), ("swift", .string(swift)), ("image", .string(command.image))])
            try Rule.Application.Compose.write(toolchain.serialize() + "\n", at: "\(work)/toolchain-\(plan.id).json")
            let failed = await Rule.Application.Sweep.fetch(plan.members, heads: heads, into: fleet)
            let unfetched = Swift.Dictionary(failed.map { ($0.name, $0.error) }, uniquingKeysWith: { first, _ in first })
            let fetched = plan.members.filter { unfetched[$0] == nil }
            let mirrors: JSON = .object([
                (
                    "object",
                    .array(fetched.map { .object([("original", .string("https://github.com/\(Rule.organization)/\($0)")), ("mirror", .string("\(fleet)/\($0)"))]) })
                ),
                ("version", .number(1)),
            ])
            self.mirrors = mirrors.serialize()
            do throws(Rule_Model::Rule.Error) {
                try await measure(fleet: fleet, logs: logs, unfetched: unfetched)
            } catch {
                for name in plan.tested where !results.contains(where: { Swift.String($0["name"]) == name }) {
                    say(name, "notrun", "the group stopped: \(error)")
                }
                try record(since: started)
                throw error
            }
            try record(since: started)
        }

        /// Measures each package of the group in turn.
        mutating func measure(fleet: Swift.String, logs: Swift.String, unfetched: [Swift.String: Swift.String]) async throws(Rule_Model::Rule.Error) {
            for name in plan.tested {
                let t0 = Swift.ContinuousClock.now
                if t0 >= end {
                    say(name, "notrun", "the part's time ran out before this package")
                    continue
                }
                if let error = unfetched[name] {
                    say(name, "notrun", "its checkout could not be fetched: \(error)")
                    continue
                }
                guard try await measure(name, root: "\(fleet)/\(name)", logs: logs, since: t0) else { continue }
                if command.platform == "windows",
                    File.System.Stat.exists(at: try Rule.Application.Compose.path("\(fleet)/\(name)/Tests/Package.swift"))
                {
                    guard try await measure(name, root: "\(fleet)/\(name)/Tests", logs: logs, since: t0) else { continue }
                }
                say(name, "green", "", since: t0)
            }
        }

        /// Writes the results and the timing, and copies named for the group.
        func record(since started: Swift.ContinuousClock.Instant) throws(Rule_Model::Rule.Error) {
            Rule.Application.Sweep.remove(scratch)
            let seconds = Swift.Int((Swift.ContinuousClock.now - started).components.seconds)
            let timing = JSON.object([("part", .string(plan.id)), ("seconds", .number(seconds))]).serialize() + "\n"
            try Rule.Application.Compose.write(timing, at: "\(work)/timing.json")
            try Rule.Application.Compose.write(timing, at: "\(work)/timing-\(plan.id).json")
            let lines = results.map { $0.serialize() + "\n" }.joined()
            try Rule.Application.Compose.write(lines, at: "\(work)/results.jsonl")
            try Rule.Application.Compose.write(lines, at: "\(work)/results-\(plan.id).jsonl")
            var counts: [Swift.String: Swift.Int] = [:]
            for result in results { counts[Swift.String(result["state"]), default: 0] += 1 }
            print("results: \(counts.keys.sorted().map { "\($0) \(counts[$0] ?? 0)" }.joined(separator: ", "))")
        }
    }
}

extension Rule.Application.Sweep.Package.Run {
    /// Resolves, builds and tests one package root; whether it is green so far. A step that fails says the
    /// package's state.
    mutating func measure(
        _ name: Swift.String,
        root: Swift.String,
        logs: Swift.String,
        since t0: Swift.ContinuousClock.Instant
    ) async throws(Rule_Model::Rule.Error) -> Swift.Bool {
        try Rule.Application.Compose.make("\(root)/.swiftpm/configuration")
        try Rule.Application.Compose.write(mirrors + "\n", at: "\(root)/.swiftpm/configuration/mirrors.json")
        Rule.Application.Sweep.remove(scratch)
        let directory = File.Directory(try Rule.Application.Compose.path(root))
        let scratch = ["--scratch-path", self.scratch]
        let resolve = try await swiftpm(["package", "resolve"] + scratch, in: directory, log: "\(logs)/\(name).resolve.log", seconds: 1200)
        guard resolve.status == .exited(code: 0) else {
            let network = ["Failed to clone", "Could not resolve host", "no connectivity", "Failed to connect", "unable to access"]
            if network.contains(where: { resolve.text.contains($0) }) {
                say(name, "notrun", "the resolve needed the network and failed: \(Self.firstError(in: resolve.text) ?? "")", since: t0)
            } else {
                judge(name, step: "resolve", run: resolve, since: t0)
            }
            return false
        }
        if let mismatch = try mismatch() {
            say(name, "notrun", "a dependency did not resolve at the sweep's head: \(mismatch)", since: t0)
            return false
        }
        switch command.platform {
        case "windows":
            let build = try await swiftpm(["build", "--enable-all-traits"] + command.flags + scratch, in: directory, log: "\(logs)/\(name).build.log", seconds: 2700)
            guard build.status == .exited(code: 0) else {
                judge(name, step: "build", run: build, since: t0)
                return false
            }
            let manifest = try Rule_Model::Rule.Composition.text(at: try Rule.Application.Compose.path("\(root)/Package.swift"))
            guard manifest.contains("testTarget") else { return true }
            let test = try await swiftpm(["test", "--enable-all-traits"] + command.flags + scratch, in: directory, log: "\(logs)/\(name).test.log", seconds: 1500)
            guard test.status == .exited(code: 0) else {
                judge(name, step: "test", run: test, since: t0)
                return false
            }
            return true

        default:
            let toolset = "\(work)/embedded-toolset.json"
            try Rule.Application.Compose.write(
                #"{"schemaVersion": "1.0", "swiftCompiler": {"extraCLIOptions": ["-enable-experimental-feature", "Embedded"]}}"# + "\n",
                at: toolset
            )
            var targets: [Swift.String] = []
            if let target = graph[name]?.target, !target.isEmpty {
                targets = [target]
            } else {
                let dump = try await tool.swift(["package", "dump-package"] + scratch, in: directory, log: "\(logs)/\(name).dump.log", timeout: .seconds(600))
                guard dump.status == .exited(code: 0) else {
                    judge(name, step: "dump-package", run: dump, since: t0)
                    return false
                }
                let text = dump.text.drop { $0 != "{" }
                var json: JSON = .null
                do { json = try JSON.parse(Swift.String(text)) } catch {}
                for target in Rule_Model::Rule.Sweep.Embedded.targets(of: json) {
                    let declared = (json["targets"].array ?? []).first { Swift.String($0["name"]) == target }
                    let path = declared.map { Swift.String($0["path"]) }.flatMap { $0.isEmpty ? nil : $0 } ?? "Sources/\(target)"
                    if try Self.imports(test: "\(root)/\(path)") { continue }
                    targets.append(target)
                }
                guard !targets.isEmpty else {
                    say(
                        name,
                        "notrun",
                        "it has no library target Embedded Swift can build (each is a macro, links swift-syntax or uses a test framework, an integration or test support)",
                        since: t0
                    )
                    return false
                }
            }
            for target in targets {
                let build = try await swiftpm(
                    ["build", "--build-system", "native", "--toolset", toolset, "--target", target] + command.flags + scratch,
                    in: directory,
                    log: "\(logs)/\(name).build.log",
                    seconds: 2700
                )
                guard build.status == .exited(code: 0) else {
                    judge(name, step: "build", run: build, since: t0)
                    return false
                }
            }
            return true
        }
    }

    /// Runs `swift` with the arguments, once more when SwiftPM itself crashed (a segmentation fault or an illegal
    /// instruction) before compiling anything.
    func swiftpm(
        _ arguments: [Swift.String],
        in directory: File.Directory,
        log: Swift.String,
        seconds: Swift.Int
    ) async throws(Rule_Model::Rule.Error) -> (status: Process.Status, text: Swift.String) {
        let first = try await tool.swift(arguments, in: directory, log: log, timeout: .seconds(seconds))
        guard Self.crashed(first.status) else { return first }
        print("SwiftPM crashed with \(first.status); once more")
        return try await tool.swift(arguments, in: directory, log: log, timeout: .seconds(seconds))
    }

    /// Whether a status is SwiftPM's own crash: a segmentation fault (11) or an illegal instruction (4).
    static func crashed(_ status: Process.Status) -> Swift.Bool {
        status == .signaled(signal: 11) || status == .signaled(signal: 4) || status == .exited(code: 139) || status == .exited(code: 132)
    }

    /// The state of a step that failed.
    mutating func judge(_ name: Swift.String, step: Swift.String, run: (status: Process.Status, text: Swift.String), since t0: Swift.ContinuousClock.Instant) {
        if run.status == .signaled(signal: 9) || run.status == .exited(code: 124) || run.status == .exited(code: 137) {
            say(name, "notrun", "\(step) reached its time limit", since: t0)
            return
        }
        if Self.crashed(run.status) {
            say(name, "notrun", "SwiftPM crashed twice in \(step) (\(run.status))", since: t0)
            return
        }
        if let owner = Self.owner(in: run.text), owner != name {
            say(name, "notbuilt", "it depends on \(owner): \(Self.firstError(in: run.text) ?? "")", since: t0)
            return
        }
        let last = Rule_Model::Rule.Composition.Log.plain(run.text).split(separator: "\n").last.map { Swift.String($0.prefix(300)) } ?? ""
        say(name, "red", Self.firstError(in: run.text) ?? "\(step) ended with \(run.status): \(last)", since: t0)
    }

    /// Every resolved repository of the organization at the sweep's head, or the first that is not.
    func mismatch() throws(Rule_Model::Rule.Error) -> Swift.String? {
        let checkouts = "\(scratch)/checkouts"
        guard File(try Rule.Application.Compose.path(checkouts)).stat.isDirectory else { return nil }
        for name in try Rule.Application.Sweep.Graph.entries(of: checkouts).sorted() {
            guard let want = heads[name] else { continue }
            var got = ""
            do { got = try Git.Client().head(at: try Rule.Application.Compose.path("\(checkouts)/\(name)")).description } catch {}
            if got != want { return "\(name) is at \(got.prefix(7)), not \(want.prefix(7))" }
        }
        return nil
    }

    /// The first error of a log, the compiler's own first, with the path before `fleet/` or `checkouts/` taken out;
    /// at most 400 characters.
    static func firstError(in text: Swift.String) -> Swift.String? {
        let lines = Rule_Model::Rule.Composition.Log.plain(text).replacing("\r", with: "").split(separator: "\n")
        let signs = [": error: ", "recorded an issue", "✘", "Fatal error", "Assertion failed", "Precondition failed", "exited with signal"]
        guard let line = lines.first(where: compiler) ?? lines.first(where: { line in signs.contains { line.contains($0) } || line.hasPrefix("error: ") })
        else { return nil }
        var shown = Swift.String(line)
        for marker in ["fleet", "checkouts"] {
            for separator in ["/", "\\"] {
                if let range = shown.firstRange(of: "\(separator)\(marker)\(separator)") {
                    shown = marker + "/" + shown[range.upperBound...]
                    return Swift.String(shown.prefix(400))
                }
            }
        }
        return Swift.String(shown.prefix(400))
    }

    /// The repository whose files the compiler's first error names under `checkouts`, if any.
    static func owner(in text: Swift.String) -> Swift.String? {
        let lines = Rule_Model::Rule.Composition.Log.plain(text).split(separator: "\n")
        guard let line = lines.first(where: compiler) else { return nil }
        for separator in ["/", "\\"] {
            if let range = line.firstRange(of: "\(separator)checkouts\(separator)") {
                let name = line[range.upperBound...].prefix { $0 != "/" && $0 != "\\" }
                return name.isEmpty ? nil : Swift.String(name)
            }
        }
        return nil
    }

    /// Whether a line is a compiler's error, `<file>:<line>:<column>: error: `.
    static func compiler(_ line: Swift.Substring) -> Swift.Bool {
        guard let range = line.firstRange(of: ": error: ") else { return false }
        let place = line[..<range.lowerBound].split(separator: ":", omittingEmptySubsequences: false)
        guard place.count >= 3 else { return false }
        return place.suffix(2).allSatisfy { !$0.isEmpty && $0.allSatisfy(\.isNumber) }
    }

    /// Whether a Swift file under a target's directory imports Testing or XCTest.
    static func imports(test directory: Swift.String) throws(Rule_Model::Rule.Error) -> Swift.Bool {
        let path = try Rule.Application.Compose.path(directory)
        guard File(path).stat.isDirectory else { return false }
        var found = false
        var files: [Swift.String] = []
        do {
            try File.Directory(path).walk.files { file in
                if "\(file.path)".hasSuffix(".swift") { files.append("\(file.path)") }
                return .continue
            }
        } catch {}
        for file in files where !found {
            var text = ""
            do { text = try Rule_Model::Rule.Composition.text(at: try Rule.Application.Compose.path(file)) } catch {}
            found = Rule_Model::Rule.Sweep.Embedded.imports(test: text)
        }
        return found
    }
}
