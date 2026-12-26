#if Command
    import Async_Fanout
    import File_System
    import Rule
    import Rule_Composition
    import Rule_Fork
    internal import Package

    extension Rule.Application.Fork.Eval.Sides {
        typealias Runner = Rule.Application.Fork.Eval.Runner
        typealias Suite = Rule::Rule.Fork.Eval.Suite

        static let optimized = ["-c", "release", "-Xswiftc", "-enable-testing"]

        func tests(_ subject: Rule::Rule.Fork.Oracle.Subject, _ counter: Counter) async throws(Rule::Rule.Error) -> Found {
            let name = Rule.Application.Fork.Eval.name(of: subject.upstream)
            let package = "\(work)/tests/fork/\(name)"
            let clone = "\(work)/tests/original/\(name)"
            let checkout = fork
            let laid = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                try Rule.Application.Fork.Oracle.lay(checkout, with: subject.upstream, at: subject.matches, clone: clone, into: package)
            }
            let compiled = try await Rule.Application.Fork.Oracle.compile(
                File.Directory(try Rule.Application.Compose.path(package)),
                at: package,
                roots: laid.roots(package: package, checkout: checkout, clone: clone),
                tests: laid.folders,
                options: Self.optimized,
                log: "\(work)/fork-tests"
            )
            try await build(subject, at: clone, without: compiled.aside.map(\.file), tests: laid.folders)
            let before = try await Runner(package: clone, side: "original", counter)
            let after = try await Runner(package: package, side: "fork", counter)
            let modules = Swift.Set(laid.theirs.map { Package::Package.Module(of: $0).name })
            let suites = before.suites.filter { modules.contains($0.module) && after.suites.contains($0) }
            guard !suites.isEmpty else { throw .process("the two sides share no test suite") }
            let floors = await Self.floors(of: suites, before, after, counter)
            return Found(
                await Async.Fanout().map(suites) { suite in
                    (
                        suite.name, await before.count(suite, less: floors["original \(suite.floor)"], counter),
                        await after.count(suite, less: floors["fork \(suite.floor)"], counter)
                    )
                }
            )
        }

        func build(
            _ subject: Rule::Rule.Fork.Oracle.Subject,
            at clone: Swift.String,
            without aside: [Swift.String],
            tests: Swift.Set<Swift.String>
        ) async throws(Rule::Rule.Error) {
            func compile(log: Swift.String) async throws(Rule::Rule.Error) {
                _ = try await Rule.Application.Fork.Oracle.compile(
                    File.Directory(try Rule.Application.Compose.path(clone)),
                    at: clone,
                    roots: [clone: ""],
                    tests: tests,
                    options: Self.optimized,
                    log: log
                )
            }
            func lay() async throws(Rule::Rule.Error) {
                _ = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                    try Rule.Application.Fork.Oracle.lay(subject.upstream, at: subject.matches, to: clone, without: aside)
                }
            }
            try await lay()
            var pins = try Rule.Application.Fork.Pins(of: clone)
            do throws(Rule::Rule.Error) {
                try await compile(log: "\(work)/original-tests")
            } catch {
                guard pins == .kept else { throw error }
                try await lay()
                pins.remove(from: clone, after: "\(error)")
                try await compile(log: "\(work)/original-unpinned-tests")
            }
        }

        private static func floors(
            of suites: [Suite],
            _ before: Runner,
            _ after: Runner,
            _ counter: Counter
        ) async -> [Swift.String: Rule::Rule.Fork.Eval.Amounts] {
            var floors: [Swift.String: Rule::Rule.Fork.Eval.Amounts] = [:]
            for suite in suites where floors["original \(suite.floor)"] == nil {
                for runner in [before, after] { floors["\(runner.side) \(suite.floor)"] = await runner.floor(of: suite, counter) }
            }
            return floors
        }
    }
#endif
