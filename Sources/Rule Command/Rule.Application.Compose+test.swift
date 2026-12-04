import Either
import File_System
import Git
import Rule_Composition
public import Rule_Model
import JSON
import Kernel
import Package_Manager
import Process

extension Rule.Application.Compose {
    /// The platform a result names when `--platform` names none.
    static var platformName: Swift.String {
        #if os(Linux)
            "linux"
        #elseif os(macOS)
            "macos"
        #elseif os(Windows)
            "windows"
        #else
            "unknown"
        #endif
    }

    /// Writes the composition, builds it, and runs the tests of each member alone; one result for each member,
    /// or for each that `--with-tests` names when it names one.
    ///
    /// The build goes in rounds. A member whose tests do not compile stays without its tests; a member whose
    /// sources do not compile leaves the composition with every member that depends on it; and the rest is
    /// written and built again, until it builds or the rounds run out. Each run's output is kept in the
    /// composition's `logs` directory.
    func test(
        _ members: [Rule_Model::Rule.Composition.Member],
        in directory: File.Directory
    ) async throws(Rule_Model::Rule.Error) -> [Rule_Model::Rule.Composition.Result] {
        let logs = "\(directory.path)/logs"
        let earlier = try Self.path(logs)
        if File.System.Stat.exists(at: earlier) {
            do throws(File.System.Delete.Error) {
                try File.System.Delete.delete(at: earlier, recursive: true)
            } catch {
                throw .filesystem("cannot remove the logs of an earlier run, \(logs): \(error)")
            }
        }
        try Self.make(logs)
        let platform = platform.isEmpty ? Self.platformName : platform
        var results: [Swift.String: Rule_Model::Rule.Composition.Result] = [:]
        func say(_ member: Rule_Model::Rule.Composition.Member, _ state: Rule_Model::Rule.Composition.Result.State, _ detail: Swift.String, tests: Swift.Int? = nil) {
            guard results["\(member.name)"] == nil, tested.isEmpty || tested.contains("\(member.name)") else { return }
            results["\(member.name)"] = .init(
                name: member.name, sha: Self.sha(of: member), platform: platform, state: state, detail: detail, tests: tests
            )
        }
        func ordered() -> [Rule_Model::Rule.Composition.Result] {
            results.values.sorted { "\($0.name)" < "\($1.name)" }
        }
        var removed: Swift.Set<Swift.String> = []
        var untested: Swift.Set<Swift.String> = []
        let rounds = Swift.max(self.rounds ?? 16, 1)
        var built: Rule_Model::Rule.Composition?
        for round in 1...rounds {
            let kept = members.filter { !removed.contains("\($0.name)") }.map { member in
                var member = member
                if untested.contains("\(member.name)") { member.tested = false }
                return member
            }
            let composition = try Rule_Model::Rule.Composition(kept, traits: defaults ? .defaults : .declared)
            for departure in composition.departures {
                removed.insert("\(departure.member)")
                guard let member = kept.first(where: { $0.name == departure.member }) else { continue }
                say(member, departure.state, departure.detail)
            }
            try await Self.blocking { () throws(Rule_Model::Rule.Error) in try composition.write(into: directory) }
            let build = try await swift(
                ["build", "--build-tests"] + configurationArguments,
                in: directory,
                log: "\(logs)/build-\(round).log"
            )
            print("round \(round): \(kept.count) packages, swift build ended with \(build.status)")
            if build.status == .exited(code: 0) {
                built = composition
                break
            }
            let failures = composition.failures(in: build.text, root: "\(directory.path)")
            guard !failures.isEmpty else {
                let first = Rule_Model::Rule.Composition.Log.plain(build.text).split(separator: "\n").first { $0.contains("error:") }
                let reason: Swift.String
                if build.status == .signaled(signal: 9) {
                    reason = "the build was killed (round \(round)); it may have run out of memory"
                } else {
                    reason = "the build failed without an error in a repository's files: \(first.map(Swift.String.init) ?? "\(build.status)")"
                }
                for member in kept { say(member, .notrun, reason) }
                return ordered()
            }
            var leaving: [Package.Name] = []
            for failure in failures {
                guard let member = kept.first(where: { $0.name == failure.member }) else { continue }
                if failure.inTests && member.tested {
                    untested.insert("\(member.name)")
                    say(member, .red, "its tests do not compile: \(failure.message)")
                } else {
                    say(member, .red, "its sources do not compile: \(failure.message)")
                    leaving.append(member.name)
                }
            }
            for name in leaving {
                removed.insert("\(name)")
                for dependent in Rule_Model::Rule.Composition.dependents(of: [name], among: kept) {
                    removed.insert("\(dependent)")
                    guard let member = kept.first(where: { $0.name == dependent }) else { continue }
                    say(member, .notbuilt, "it depends on \(name), whose sources do not compile")
                }
            }
        }
        guard let composition = built else {
            for member in members { say(member, .notrun, "the build did not succeed in \(rounds) rounds") }
            return ordered()
        }
        let seconds = timeout ?? 1800
        for member in composition.members where results["\(member.name)"] == nil {
            guard member.tested else {
                say(member, .excepted, "--without-tests leaves its tests out")
                continue
            }
            let modules = composition.modules(of: member)
            guard !modules.isEmpty else {
                say(member, .green, "it builds; it has no tests")
                continue
            }
            let run = try await swift(
                ["test", "--skip-build"] + configurationArguments + ["--filter", "^(\(modules.joined(separator: "|")))\\."],
                in: directory,
                log: "\(logs)/test-\(member.name).log",
                timeout: .seconds(seconds)
            )
            let count = Rule_Model::Rule.Composition.Log.tests(in: run.text)
            switch run.status {
            case .exited(code: 0):
                say(member, .green, "its tests pass", tests: count)
            case .signaled(signal: 9):
                say(member, .red, "its tests did not end within \(seconds) s", tests: count)
            default:
                let failure = Rule_Model::Rule.Composition.Log.failure(in: run.text) ?? "swift test ended with \(run.status)"
                say(member, .red, "a test fails: \(failure)", tests: count)
            }
        }
        return ordered()
    }

    /// The arguments that choose the build configuration. A release build allows `@testable import` only with
    /// testing enabled.
    var configurationArguments: [Swift.String] {
        configuration == "release" ? ["-c", "release", "-Xswiftc", "-enable-testing"] : ["-c", configuration]
    }

    /// Writes the results as JSON Lines into the composition's `results.jsonl`, and one line for each to standard
    /// output.
    static func record(_ results: [Rule_Model::Rule.Composition.Result], in directory: File.Directory) throws(Rule_Model::Rule.Error) {
        var lines = ""
        for result in results {
            lines += result.jsonString() + "\n"
            let tests = result.tests.map { ", \($0) tests" } ?? ""
            print("\(result.name): \(result.state.rawValue)\(tests): \(result.detail)")
        }
        try write(lines, at: "\(directory.path)/results.jsonl")
    }

    /// Runs `swift` with the arguments in the directory, keeps what it writes in the log, and gives its status and
    /// its output. It blocks a thread of the shared pool, not one of the async runtime.
    private func swift(
        _ arguments: [Swift.String],
        in directory: File.Directory,
        log: Swift.String,
        timeout: Swift.Duration? = nil
    ) async throws(Rule_Model::Rule.Error) -> (status: Process.Status, text: Swift.String) {
        let launcher = Package.Manager.launcher
        #if os(Windows)
            let prefix = ["/c", "swift"]
        #else
            let prefix = ["swift"]
        #endif
        let path = directory.path
        let output = try await Self.blocking { () throws(Rule_Model::Rule.Error) -> Process.Output in
            do throws(Process.Error) {
                return try Process.Spawn.run(
                    .init(
                        executable: launcher,
                        arguments: prefix + arguments,
                        stdout: .pipe,
                        stderr: .pipe,
                        directory: path,
                        timeout: timeout
                    )
                )
            } catch {
                throw .process("cannot run swift \(arguments.joined(separator: " ")): \(error)")
            }
        }
        let text =
            Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
            + Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self)
        try Self.write("$ swift \(arguments.joined(separator: " "))\n\(text)\n\(output.status)\n", at: log)
        return (output.status, text)
    }

    /// The commit of a member's checkout, or empty when it is not a Git checkout.
    static func sha(of member: Rule_Model::Rule.Composition.Member) -> Swift.String {
        do throws(Git.Client.Error) {
            return try Git.Client().head(at: member.checkout.path).rawValue
        } catch {
            return ""
        }
    }

    static func make(_ text: Swift.String) throws(Rule_Model::Rule.Error) {
        let directory = File.Directory(try path(text))
        do throws(File.System.Create.Directory.Error) {
            try directory.create.recursive()
        } catch {
            throw .filesystem("cannot create \(text): \(error)")
        }
    }

    static func write(_ text: Swift.String, at file: Swift.String) throws(Rule_Model::Rule.Error) {
        let target = File(try path(file))
        do throws(File.System.Write.Atomic.Error) {
            try target.write.atomic(text)
        } catch {
            throw .filesystem("cannot write \(file): \(error)")
        }
    }
}
