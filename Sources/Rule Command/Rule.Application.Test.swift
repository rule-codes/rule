package import Command
import Console
import File_System
import Process
package import Rule
import Rule_Composition

extension Rule.Application {
    package struct Test: Sendable, Command::Command.`Protocol` {
        package init() {}
    }
}

extension Rule.Application.Test {
    package static var configuration: Command::Command.Configuration {
        .init(
            name: "test",
            abstract: "Build and test the package in the current directory as each repository's CI does.",
            discussion: """
                In release, with every trait on: swift test when Package.swift declares a test target, else swift \
                build; then swift test of the second package of tests when Tests/Package.swift is there. Each step \
                writes its output line by line, so a test that hangs leaves a line that names it. The exit status is \
                that of the first step that fails, or 0.
                """
        )
    }

    package static var schema: Command::Command.Schema.Definition<Self> {
        .init {}
    }

    package static func steps(manifest: Swift.String, tests: Swift.Bool) -> [(directory: Swift.String, arguments: [Swift.String])] {
        let release = ["-c", "release", "--enable-all-traits"]
        var steps: [(directory: Swift.String, arguments: [Swift.String])] = [(".", ["--version"])]
        steps.append((".", (manifest.contains("testTarget") ? ["test"] : ["build"]) + release))
        if tests { steps.append(("Tests", ["test"] + release)) }
        return steps
    }

    package mutating func run() async throws(Rule::Rule.Error) {
        let manifest = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("Package.swift"))
        let tests = File.System.Stat.exists(at: try Rule.Application.Compose.path("Tests/Package.swift"))
        for step in Self.steps(manifest: manifest, tests: tests) {
            let shown = (["swift"] + step.arguments).joined(separator: " ")
            Console.Output.error("rule codes test: \(shown) in \(step.directory)\n")
            let code = try await Self.swift(step.arguments, in: step.directory)
            if code != 0 {
                Console.Output.error("rule codes test: \(shown) in \(step.directory) exited with \(code)\n")
                Process.Exit.normal(code)
            }
        }
    }

    static func swift(_ arguments: [Swift.String], in directory: Swift.String) async throws(Rule::Rule.Error) -> Swift.Int32 {
        let path = try Rule.Application.Compose.path(directory)
        let script = "if command -v stdbuf > /dev/null; then exec stdbuf -oL swift \"$@\" >&2; else exec swift \"$@\" >&2; fi"
        return try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
            do throws(Process.Error) {
                let output = try Process.Spawn.run(.init(executable: "/bin/sh", arguments: ["-c", script, "sh"] + arguments, directory: path))
                switch output.status {
                case .exited(let value): return value
                case .signaled(let signal), .stopped(let signal): return 128 + signal
                }
            } catch {
                throw .process("cannot run swift \(arguments.prefix(2).joined(separator: " ")): \(error)")
            }
        }
    }
}
