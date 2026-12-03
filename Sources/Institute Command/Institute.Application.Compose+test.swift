import Either
import File_System
import Git_Foundation
import Institute_Composition
public import Institute_Model
import JSON
import Kernel
import Package_Manager
import Process

extension Institute.Application.Compose {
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

    /// Builds the written composition and runs the tests of each member alone, and gives one result for each
    /// member. Each run's output is kept in the composition's `logs` directory.
    func test(
        _ composition: Institute.Composition,
        in directory: File.Directory
    ) async throws(Institute.Error) -> [Institute.Composition.Result] {
        let logs = "\(directory.path)/logs"
        try Self.make(logs)
        let platform = platform.isEmpty ? Self.platformName : platform
        var results: [Institute.Composition.Result] = []
        func say(_ member: Institute.Composition.Member, _ state: Institute.Composition.Result.State, _ detail: Swift.String, tests: Swift.Int? = nil) {
            results.append(
                .init(name: member.name, sha: Self.sha(of: member), platform: platform, state: state, detail: detail, tests: tests)
            )
        }
        let build = try await swift(["build", "--build-tests"] + configurationArguments, in: directory, log: "\(logs)/build.log")
        guard build.status == .exited(code: 0) else {
            let first = Institute.Composition.Log.plain(build.text).split(separator: "\n").first { $0.contains("error:") }
            let reason = first.map { "the build failed: \(Institute.Composition.Log.shortened(Swift.String($0)))" } ?? "the build failed"
            for member in composition.members { say(member, .notrun, reason) }
            return results
        }
        let seconds = timeout ?? 1800
        for member in composition.members {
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
            let count = Institute.Composition.Log.tests(in: run.text)
            switch run.status {
            case .exited(code: 0):
                say(member, .green, "its tests pass", tests: count)
            case .signaled(signal: 9):
                say(member, .red, "its tests did not end within \(seconds) s", tests: count)
            default:
                let failure = Institute.Composition.Log.failure(in: run.text) ?? "swift test ended with \(run.status)"
                say(member, .red, "a test fails: \(failure)", tests: count)
            }
        }
        return results
    }

    /// The arguments that choose the build configuration. A release build allows `@testable import` only with
    /// testing enabled.
    var configurationArguments: [Swift.String] {
        configuration == "release" ? ["-c", "release", "-Xswiftc", "-enable-testing"] : ["-c", configuration]
    }

    /// Writes the results as JSON Lines into the composition's `results.jsonl`, and one line for each to standard
    /// output.
    static func record(_ results: [Institute.Composition.Result], in directory: File.Directory) throws(Institute.Error) {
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
    ) async throws(Institute.Error) -> (status: Process.Status, text: Swift.String) {
        let launcher = Package.Manager.launcher
        #if os(Windows)
            let prefix = ["/c", "swift"]
        #else
            let prefix = ["swift"]
        #endif
        let path = directory.path
        let output = try await Self.blocking { () throws(Institute.Error) -> Process.Output in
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
    static func sha(of member: Institute.Composition.Member) -> Swift.String {
        do throws(Git.Client.Error) {
            return try Git.Client().head(at: member.checkout.path).rawValue
        } catch {
            return ""
        }
    }

    static func make(_ text: Swift.String) throws(Institute.Error) {
        let directory = File.Directory(try path(text))
        do throws(File.System.Create.Directory.Error) {
            try directory.create.recursive()
        } catch {
            throw .filesystem("cannot create \(text): \(error)")
        }
    }

    static func write(_ text: Swift.String, at file: Swift.String) throws(Institute.Error) {
        let target = File(try path(file))
        do throws(File.System.Write.Atomic.Error) {
            try target.write.atomic(text)
        } catch {
            throw .filesystem("cannot write \(file): \(error)")
        }
    }
}
