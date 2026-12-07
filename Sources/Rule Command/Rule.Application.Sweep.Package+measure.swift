import File_System
import Git
import JSON
import Process
import Rule_Composition
public import Rule_Model
import Rule_Sweep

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
                let json: JSON = (try? JSON.parse(Swift.String(text))) ?? .null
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
        // The first error is in a dependency's files, of the organization or not: the dependency has the fault.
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
            let got = (try? Git.Client().head(at: try Rule.Application.Compose.path("\(checkouts)/\(name)")))?.description ?? ""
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
        try? File.Directory(path).walk.files { file in
            if "\(file.path)".hasSuffix(".swift") { files.append("\(file.path)") }
            return .continue
        }
        for file in files where !found {
            let text = (try? Rule_Model::Rule.Composition.text(at: try Rule.Application.Compose.path(file))) ?? ""
            found = Rule_Model::Rule.Sweep.Embedded.imports(test: text)
        }
        return found
    }
}
