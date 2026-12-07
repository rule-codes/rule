import Either
import File_System
import Git
import JSON
import Kernel
import Package_Manager
import Process
import Rule_Composition
public import Rule_Model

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
        let logs = try Self.logs(in: directory)
        let platform = platform.isEmpty ? Self.platformName : platform
        var results: [Swift.String: Rule_Model::Rule.Composition.Result] = [:]
        func say(_ member: Rule_Model::Rule.Composition.Member, _ state: Rule_Model::Rule.Composition.Result.State, _ detail: Swift.String, tests: Swift.Int? = nil) {
            guard results["\(member.name)"] == nil, tested.isEmpty || tested.contains("\(member.name)") else { return }
            results["\(member.name)"] = .init(
                name: member.name,
                sha: Self.sha(of: member),
                platform: platform,
                state: state,
                detail: detail,
                tests: tests
            )
        }
        func ordered() -> [Rule_Model::Rule.Composition.Result] {
            results.values.sorted { "\($0.name)" < "\($1.name)" }
        }
        let outcome = try await building(members, in: directory, logs: logs)
        for verdict in outcome.verdicts {
            guard let member = members.first(where: { $0.name == verdict.member }) else { continue }
            say(member, verdict.state, verdict.detail)
        }
        guard let composition = outcome.composition else { return ordered() }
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
            let run = try await tests(of: member, modules: modules, in: directory, log: "\(logs)/test-\(member.name).log", seconds: seconds)
            let count = Rule_Model::Rule.Composition.Log.tests(in: run.text)
            switch run.status {
            case .exited(code: 0) where !Rule_Model::Rule.Composition.Log.failed(in: run.text):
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

    /// Writes the composition and builds it, without its tests running: one result for each member, or for each
    /// that `--with-tests` names when it names one. A member that builds is green.
    func built(
        _ members: [Rule_Model::Rule.Composition.Member],
        in directory: File.Directory
    ) async throws(Rule_Model::Rule.Error) -> [Rule_Model::Rule.Composition.Result] {
        let logs = try Self.logs(in: directory)
        let platform = platform.isEmpty ? Self.platformName : platform
        let outcome = try await building(members, in: directory, logs: logs)
        var results: [Rule_Model::Rule.Composition.Result] = []
        for member in members where tested.isEmpty || tested.contains("\(member.name)") {
            let verdict = outcome.verdicts.first { $0.member == member.name }
            results.append(
                .init(
                    name: member.name,
                    sha: Self.sha(of: member),
                    platform: platform,
                    state: verdict?.state ?? .green,
                    detail: verdict?.detail ?? "it builds; its tests were not run"
                )
            )
        }
        print("built in \(outcome.runs) runs of the build tool")
        return results.sorted { "\($0.name)" < "\($1.name)" }
    }

    /// The composition's `logs` directory, emptied of an earlier run's logs.
    static func logs(in directory: File.Directory) throws(Rule_Model::Rule.Error) -> Swift.String {
        let logs = "\(directory.path)/logs"
        let earlier = try path(logs)
        if File.System.Stat.exists(at: earlier) {
            do throws(File.System.Delete.Error) {
                try File.System.Delete.delete(at: earlier, contents: true ? .deleted : .kept)
            } catch {
                throw .filesystem("cannot remove the logs of an earlier run, \(logs): \(error)")
            }
        }
        try make(logs)
        return logs
    }

    /// Runs one member's tests and gives the run's status and output.
    ///
    /// On macOS the member's test bundle is started directly, with `xcrun xctest`, which runs its XCTest and its
    /// Swift Testing tests. `swift test --filter` is not used there: before it runs one test it opens every test
    /// bundle of the package to list its tests, twice, so a run for each member lists the whole composition once
    /// for each; with 542 bundles that was more than four minutes a member. Elsewhere the package's tests are one
    /// program, and the filter costs no listing.
    private func tests(
        of member: Rule_Model::Rule.Composition.Member,
        modules: [Swift.String],
        in directory: File.Directory,
        log: Swift.String,
        seconds: Swift.Int
    ) async throws(Rule_Model::Rule.Error) -> (status: Process.Status, text: Swift.String) {
        #if os(macOS)
            let products = configuration == "release" ? "Release" : "Debug"
            let bundle = "\(directory.path)/.build/out/Products/\(products)/\(member.suite).xctest"
            if File(try Self.path(bundle)).stat.isDirectory {
                return try await run(
                    ["/usr/bin/xcrun", "xctest", bundle],
                    shown: "xcrun xctest \(bundle)",
                    in: directory,
                    log: log,
                    timeout: .seconds(seconds)
                )
            }
        #endif
        return try await swift(
            ["test", "--skip-build"] + configurationArguments + ["--filter", "^(\(modules.joined(separator: "|")))\\."],
            in: directory,
            log: log,
            timeout: .seconds(seconds)
        )
    }

    /// The arguments that choose the build configuration. A release build allows `@testable import` only with
    /// testing enabled.
    var configurationArguments: [Swift.String] {
        configuration == "release" ? ["-c", "release", "-Xswiftc", "-enable-testing"] : ["-c", configuration]
    }

    /// Writes the results as JSON Lines into the composition's `results.jsonl`, and one line for each to standard
    /// output.
    static func record(
        _ results: [Rule_Model::Rule.Composition.Result],
        in directory: File.Directory,
        shown: (Rule_Model::Rule.Composition.Result) -> Swift.Bool = { _ in true }
    ) throws(Rule_Model::Rule.Error) {
        var lines = ""
        for result in results {
            lines += result.json.serialize() + "\n"
            guard shown(result) else { continue }
            let tests = result.tests.map { ", \($0) tests" } ?? ""
            print("\(result.name): \(result.state.rawValue)\(tests): \(result.detail)")
        }
        try write(lines, at: "\(directory.path)/results.jsonl")
    }

    /// Stops when a package SwiftPM fetched names a member by address: the composition has that member at a path,
    /// and SwiftPM 6.4 then walks every path of the graph and does not end. The fetched packages are the
    /// directories of the composition's `.build/checkouts`.
    static func refuse(
        fetched directory: File.Directory,
        naming members: [Rule_Model::Rule.Composition.Member]
    ) throws(Rule_Model::Rule.Error) {
        let root = try path("\(directory.path)/.build/checkouts")
        guard File(root).stat.isDirectory else { return }
        let listed: [File.Directory.Entry]
        do throws(File.Directory.Contents.Error) {
            listed = try File.Directory.Contents.list(at: File.Directory(root))
        } catch {
            throw .filesystem("cannot list \(root): \(error)")
        }
        let names = Swift.Set(members.map { "\($0.name)" })
        var found: [Swift.String] = []
        for entry in listed {
            let name = Swift.String(lossy: entry.name)
            let manifest = try path("\(root)/\(name)/Package.swift")
            guard File.System.Stat.exists(at: manifest) else { continue }
            let named = Rule_Model::Rule.Composition.repositories(
                of: Rule.organization,
                namedIn: try Rule_Model::Rule.Composition.text(at: manifest)
            ).intersection(names)
            if !named.isEmpty { found.append("\(name) (names \(named.sorted().joined(separator: ", ")))") }
        }
        guard found.isEmpty else {
            throw .configuration(
                "a fetched package names a repository of the list by address, so the graph would not load: "
                    + found.sorted().joined(separator: "; ") + ". Add it to the list, or take it out of what depends on it"
            )
        }
    }

    /// Runs `swift` with the arguments in the directory and gives its status and its output. What it writes goes
    /// into the log as it arrives, so the log shows where a run is; the text is read from the log afterwards. It
    /// blocks a thread of the shared pool, not one of the async runtime.
    ///
    /// GAP(process): rule-codes/process#1. `Process.Stream` has no case that writes a stream into a file, so
    /// outside Windows a shell redirects both streams into the log. With that case this is one `Process.Spawn.run`.
    func swift(
        _ arguments: [Swift.String],
        in directory: File.Directory,
        log: Swift.String,
        timeout: Swift.Duration? = nil
    ) async throws(Rule_Model::Rule.Error) -> (status: Process.Status, text: Swift.String) {
        #if os(Windows)
            let prefix = [Package.Manager.launcher, "/c", "swift"]
        #else
            let prefix = [Package.Manager.launcher, "swift"]
        #endif
        return try await run(prefix + arguments, shown: "swift \(arguments.joined(separator: " "))", in: directory, log: log, timeout: timeout)
    }

    /// Runs a program with its arguments in the directory, as `swift(_:in:log:timeout:)` does for `swift`.
    func run(
        _ program: [Swift.String],
        shown: Swift.String,
        in directory: File.Directory,
        log: Swift.String,
        timeout: Swift.Duration? = nil
    ) async throws(Rule_Model::Rule.Error) -> (status: Process.Status, text: Swift.String) {
        let path = directory.path
        let command = "$ \(shown)\n"
        #if os(Windows)
            let output = try await Self.blocking { () throws(Rule_Model::Rule.Error) -> Process.Output in
                do throws(Process.Error) {
                    return try Process.Spawn.run(
                        .init(
                            executable: program[0],
                            arguments: [Swift.String](program.dropFirst()),
                            stdout: .pipe,
                            stderr: .pipe,
                            directory: path,
                            timeout: timeout
                        )
                    )
                } catch {
                    throw .process("cannot run \(shown): \(error)")
                }
            }
            let text =
                Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
                + Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self)
            try Self.write("\(command)\(text)\n\(output.status)\n", at: log)
            return (output.status, text)
        #else
            try Self.write(command, at: log)
            let status = try await Self.blocking { () throws(Rule_Model::Rule.Error) -> Process.Status in
                do throws(Process.Error) {
                    return try Process.Spawn.run(
                        .init(
                            executable: "/bin/sh",
                            arguments: ["-c", "exec \"$@\" >> \"$0\" 2>&1", log] + program,
                            directory: path,
                            timeout: timeout
                        )
                    ).status
                } catch {
                    throw .process("cannot run \(shown): \(error)")
                }
            }
            let written = try Rule_Model::Rule.Composition.text(at: try Self.path(log))
            let text = Swift.String(written.dropFirst(command.count))
            try Self.write("\(written)\n\(status)\n", at: log)
            return (status, text)
        #endif
    }

    /// The commit of a member's checkout, or empty when it is not a Git checkout.
    static func sha(of member: Rule_Model::Rule.Composition.Member) -> Swift.String {
        do throws(Git.Client.Error) {
            return try Git.Client().head(at: member.checkout.path).description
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
