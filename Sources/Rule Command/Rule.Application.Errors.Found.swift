import Console
import File_System
import JSON
import Process
import Rule
import Rule_Composition
import Rule_Sweep

extension Rule.Application.Errors {
    struct Found: Equatable {
        var errors: [Swift.String] = []
        var unjudged: [Swift.String] = []
        var targets = 0
        var seconds = 0
        var dependencies: Swift.Int?
    }
}

extension Rule.Application.Errors.Found {
    typealias Build = (code: Swift.Int32, text: Swift.String)

    init(in directory: Swift.String) async throws(Rule::Rule.Error) {
        let root: Swift.String
        let path = try Rule.Application.Compose.path(directory)
        do throws(File.System.Canonical.Error) {
            root = "\(try File.System.Canonical.resolve(path))"
        } catch {
            throw .filesystem("cannot resolve \(directory): \(error)")
        }
        let dump = try await Self.swift(["package", "dump-package"], in: directory, isStamped: false)
        guard dump.code == 0 else { throw .process("swift package dump-package in \(directory) exited with \(dump.code)") }
        let json: JSON
        do throws(JSON.Error) {
            json = try JSON.parse(Swift.String(dump.text.drop { $0 != "{" }))
        } catch {
            throw .process("swift package dump-package in \(directory) wrote no JSON: \(error)")
        }
        let started = Swift.ContinuousClock.now
        try await self.init(Rule.Application.Errors.Target.ordered(json), root: root) { target async throws(Rule::Rule.Error) -> Build in
            let whole = Rule.Application.Test.Limits.build
            let arguments = target.map { ["build", "--target", $0] + whole.dropFirst(2) } ?? whole
            Console.Output.error("rule codes errors: swift \(arguments.joined(separator: " ")) in \(directory)\n")
            return try await Self.swift(arguments, in: directory, isStamped: true)
        }
        seconds = Swift.Int((Swift.ContinuousClock.now - started).components.seconds)
    }

    init(
        _ targets: [Rule.Application.Errors.Target],
        root: Swift.String,
        build: (Swift.String?) async throws(Rule::Rule.Error) -> Build
    ) async throws(Rule::Rule.Error) {
        self.init(targets: targets.count)
        let whole = try await build(nil)
        dependencies = Self.dependencies(in: whole.text, targets: targets)
        guard whole.code != 0 else { return }
        var broken: Swift.Set<Swift.String> = []
        for target in targets {
            if let below = target.below.first(where: broken.contains) {
                broken.insert(target.name)
                unjudged.append("\(target.name): not judged, because \(below) below it does not compile")
                continue
            }
            let alone = try await build(target.name)
            guard alone.code != 0 else { continue }
            broken.insert(target.name)
            let named = Self.errors(in: alone.text, root: root)
            for error in named.isEmpty ? ["\(target.name): its build exited with \(alone.code) and named no file"] : named where !errors.contains(error) {
                errors.append(error)
            }
        }
        if errors.isEmpty {
            let named = Self.errors(in: whole.text, root: root)
            errors = named.isEmpty ? ["each target compiles by itself, and the build of all of them exited with \(whole.code)"] : named
        }
    }

    var isClean: Swift.Bool { errors.isEmpty && unjudged.isEmpty }

    var lines: [Swift.String] {
        let part = dependencies.map { ", \($0) s of them before the first target of the package" } ?? ""
        return errors + unjudged + ["\(errors.count) errors in \(targets) targets, \(unjudged.count) not judged, in \(seconds) s\(part)"]
    }

    func show() {
        for line in lines { print(line) }
        Console.Output.flush()
    }

    static func errors(in text: Swift.String, root: Swift.String) -> [Swift.String] {
        var found: [Swift.String] = []
        for stamped in Rule::Rule.Composition.Log.plain(text).split(separator: "\n") {
            let line = Self.unstamped(stamped).line
            var error: Swift.String?
            if Rule::Rule.Sweep.Reason.compiler(line), let range = line.firstRange(of: ": error: ") {
                error = "\(line[..<range.lowerBound]): \(line[range.upperBound...])"
            } else if line.hasPrefix("error: /"), let match = line.firstMatch(of: #/:[0-9]+:[0-9]+ /#) {
                let end = line.index(before: match.range.upperBound)
                error = "\(line[..<end].dropFirst("error: ".count)):\(line[end...])"
            }
            guard var error else { continue }
            if error.hasPrefix("\(root)/") { error.removeFirst(root.count + 1) }
            if !found.contains(error) { found.append(error) }
        }
        return found
    }

    static func dependencies(in text: Swift.String, targets: [Rule.Application.Errors.Target]) -> Swift.Int? {
        let names = Swift.Set(targets.flatMap { [$0.name, "\($0.name)-product"] })
        for stamped in Rule::Rule.Composition.Log.plain(text).split(separator: "\n") {
            let (seconds, line) = Self.unstamped(stamped)
            guard line.hasPrefix("["), let end = line.firstIndex(of: "]") else { continue }
            if names.contains(Swift.String(line[end...].dropFirst(2))) { return seconds }
        }
        return nil
    }

    static func unstamped(_ line: Swift.Substring) -> (seconds: Swift.Int?, line: Swift.String) {
        guard let tab = line.firstIndex(of: "\t"), let seconds = Swift.Int(line[..<tab]) else { return (nil, Swift.String(line)) }
        return (seconds, Swift.String(line[line.index(after: tab)...]))
    }

    static let stamped = """
        run() { if command -v stdbuf > /dev/null; then stdbuf -oL swift "$@"; else swift "$@"; fi; }
        SECONDS=0
        run "$@" 2>&1 | while IFS= read -r line; do printf '%s\\n' "$line" >&2; printf '%s\\t%s\\n' "$SECONDS" "$line"; done
        exit "${PIPESTATUS[0]}"
        """

    static func swift(_ arguments: [Swift.String], in directory: Swift.String, isStamped: Swift.Bool) async throws(Rule::Rule.Error) -> Build {
        let path = try Rule.Application.Compose.path(directory)
        let script = isStamped ? stamped : "exec swift \"$@\""
        return try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) -> Build in
            do throws(Process.Error) {
                let output = try Process.Spawn.run(
                    .init(executable: "/bin/bash", arguments: ["-c", script, "bash"] + arguments, stdout: .pipe, directory: path)
                )
                let text = Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
                switch output.status {
                case .exited(let value): return (value, text)
                case .signaled(let signal), .stopped(let signal): return (128 + signal, text)
                }
            } catch {
                throw .process("cannot run swift \(arguments.prefix(2).joined(separator: " ")): \(error)")
            }
        }
    }
}
