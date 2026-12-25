#if Command
    package import Command
    import Console
    import File_System
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition
    import Rule_Limits

    extension Rule.Application {
        package struct Test: Sendable, Command::Command.`Protocol` {
            package var required: Swift.Bool
            package var limits: Swift.Bool
            package var json: Swift.Bool
            package var built: Swift.String

            package init(required: Swift.Bool = false, limits: Swift.Bool = false, json: Swift.Bool = false, built: Swift.String = "") {
                self.required = required
                self.limits = limits
                self.json = json
                self.built = built
            }
        }
    }

    extension Rule.Application.Test {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "test",
                abstract: "Build and test the package in the current directory as each repository's CI does.",
                discussion: """
                    In release, with every trait on: when Package.swift declares a test target it first builds the sources \
                    and the tests as rule codes errors does, which names every compile error at once, and stops there when \
                    there is one; then swift test runs what was built. Without a test target it is swift build. After a failed \
                    build it names further errors for at most \(Rule.Application.Errors.Found.Bound.naming.components.seconds / 60) minutes, and not later than \
                    \(Rule.Application.Errors.Found.Bound.whole.components.seconds / 60) minutes after its start, and names each target it did not look at. The \
                    second package of tests follows when Tests/Package.swift is there. Each step \
                    writes its output line by line, so a test that hangs leaves a line that names it. The exit status is \
                    that of the first step that fails, or 0.

                    --required then compares the tests with the tests the package must have (rule-codes/Issues#270). It \
                    reads the public declarations from the symbol graph, which hand-written member satisfies which \
                    protocol, and what each test refers to, from the compiler's index, and prints one line for each \
                    declaration that owes a test: met, elsewhere (a test in another file meets it) or unmet, with the \
                    kind it owes (example, law, round trip, refusal, snapshot) and the file to write it in. A test that \
                    refers to nothing its own source file declares is printed as stray. In a product, package \
                    declarations count too. It counts only: the exit status stays 0.

                    With --built, --required builds and tests nothing: it compares on what a debug build of the tests \
                    already wrote into that build directory, as rule codes coverage --build does (the package of tests \
                    at Tests/Package.swift in its tests folder), and extracts the symbol graphs from the modules there, so \
                    nothing is built a second time.

                    --limits builds the tests and then calls their runners itself, on Linux, one test at a time, and \
                    prints one line for each finding: the rule, what it is about, the file and line where known, and \
                    what to do. T1: the tests of the package use more than \(Rule::Rule.Limits.spelled(Rule::Rule.Limits.package)) of \
                    processor time, less a run without tests. T2: a test that takes \(Rule::Rule.Limits.spelled(Rule::Rule.Limits.test)) or more by the clock is run \
                    alone, up to \(Rule::Rule.Limits.reruns) times; it is slow when its lowest processor time is over that limit, and it waits when \
                    that time is under half of it. T3: a runner that uses \(Rule::Rule.Limits.runaway) s of processor time is stopped. S1: the \
                    compiled tests import a sleep, the real clock, the date, unseeded random numbers, a socket or a \
                    process start, also behind an alias. A target whose name ends in Live Tests is held to T3 only. A finding does not \
                    change the exit status; a failed test or a stopped runner does.

                    --json prints one JSON object per line of either list instead; a line that is not met names its rule \
                    (J1, J2 or J3), and each test whose body has 40 or more characters gets a line with the SHA-256 of that \
                    body's tokens, one space between them, without layout, comments and trailing commas (J4).
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Flag(
                    \.required,
                    name: .long(.literal("required")),
                    help: .init(abstract: "Compare the tests with the tests the package must have; counts only.")
                )
                Command::Command.Option(
                    \.built,
                    name: .long(.literal("built")),
                    placeholder: "directory",
                    help: .init(abstract: "With --required, compare on this build directory; builds and tests nothing.")
                )
                Command::Command.Flag(
                    \.limits,
                    name: .long(.literal("limits")),
                    help: .init(abstract: "Measure the tests against the limits of rule-codes/Issues#270; reports only.")
                )
                Command::Command.Flag(
                    \.json,
                    name: .long(.literal("json")),
                    help: .init(abstract: "With --required or --limits, print one JSON object per line.")
                )
            }
        }

        package static func steps(
            manifest: Swift.String,
            tests: Swift.Bool,
            limits: Swift.Bool = false,
            forked: Swift.Bool = false
        ) -> [(directory: Swift.String, arguments: [Swift.String])] {
            let release = ["-c", "release", "--enable-all-traits"]
            var steps: [(directory: Swift.String, arguments: [Swift.String])] = [(".", ["--version"])]
            let whole = limits ? [Limits.build] : [Limits.build, ["test"] + release + ["--skip-build"]]
            let original = [["build"] + release, ["test", "-c", "release", "-Xswiftc", "-enable-testing"]]
            let test = forked && !limits ? original : whole
            steps += (manifest.contains("testTarget") ? test : [["build"] + release]).map { (".", $0) }
            if tests { steps += test.map { ("Tests", $0) } }
            return steps
        }

        package mutating func validate() throws(Command::Command.Error) {
            guard built.isEmpty || (required && !limits) else {
                throw .validationFailed(reason: "--built goes with --required and not with --limits")
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            guard built.isEmpty else { return await count() }
            let manifest = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("Package.swift"))
            let tests = File.System.Stat.exists(at: try Rule.Application.Compose.path("Tests/Package.swift"))
            let started = Swift.ContinuousClock.now
            let forked = Rule::Rule.Repository.forked(at: ".")
            for step in Self.steps(manifest: manifest, tests: tests, limits: limits, forked: forked) {
                if step.arguments == Limits.build {
                    let found = try await Rule.Application.Errors.Found(in: step.directory, bound: .init(started: started))
                    found.show()
                    if !found.isClean { Process.Exit.normal(1) }
                    continue
                }
                let shown = (["swift"] + step.arguments).joined(separator: " ")
                Console.Output.error("rule codes test: \(shown) in \(step.directory)\n")
                let code = try await Self.swift(step.arguments, in: step.directory)
                if code != 0 {
                    Console.Output.error("rule codes test: \(shown) in \(step.directory) exited with \(code)\n")
                    Process.Exit.normal(code)
                }
            }
            if limits { try await measure(directories: (manifest.contains("testTarget") ? ["."] : []) + (tests ? ["Tests"] : [])) }
            guard required else { return }
            await count()
        }

        private func count() async {
            do throws(Rule::Rule.Error) {
                try await Required.here(json: json, build: built).report()
            } catch {
                Console.Output.error("rule codes test --required: not counted: \(error)\n")
            }
        }

        private func measure(directories: [Swift.String]) async throws(Rule::Rule.Error) {
            var code: Swift.Int32 = 0
            do throws(Rule::Rule.Error) {
                let limits = try Limits.here(json: json)
                let package = limits.root.split(separator: "/").last.map(Swift.String.init) ?? limits.root
                let measured = try await limits.measured(package: package, directories: directories)
                limits.show(measured.findings)
                code = measured.code
            } catch {
                Console.Output.error("rule codes test --limits: not measured: \(error)\n")
            }
            guard code == 0 else { Process.Exit.normal(code) }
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
#endif
