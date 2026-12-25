#if Command
    package import Command
    import Console
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition
    import Rule_Sweep

    extension Rule.Application.Sweep {
        package struct Fixture: Sendable, Command::Command.`Protocol` {
            package var check: Swift.String
            package var into: Swift.String
            package var passing: Swift.Bool

            package init(check: Swift.String = "", into: Swift.String = "fixture", passing: Swift.Bool = false) {
                self.check = check
                self.into = into
                self.passing = passing
            }
        }
    }

    extension Rule.Application.Sweep.Fixture {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "fixture",
                abstract: "Write the work of the package that must fail, for one check of a sweep.",
                discussion: """
                    It writes heads.json, graph.json, plan.json (its part and its group are named fixture) and the \
                    shard 1 of checks.json, lint.json and hidden.json into --into, and the package must-fail \
                    as a git checkout into the folder the check reads it from (fleet/, checkfleet/, reportfleet/ or \
                    lintfleet/; a copy in pinned/ or reportpinned/ for the checks of checkfleet/ and reportfleet/, and inventory.json for allocations and validate), so that the sweep's \
                    commands measure it as they measure a repository. It fails for one stated reason per check: a \
                    failing test or a build error (the platforms), a call over its limit (allocations), README-161 \
                    (validate), README-NOTICE (readme), a function no test runs (coverage), a law function no test runs (laws), a conformance not declared \
                    (conformances), an import of Foundation (lint), and, in one package, a function that reads global \
                    storage (hidden) and one that can change executor (hops). The checks interface, readme, coverage, laws and conformances (or \
                    reports) get a second package, must-not-build, whose manifest states an error, the reason for interface. With \
                    --passing they do not fail, for a trial of the judgement. rule codes sweep judge reads what was \
                    measured. The exit status is 0, or 2 when the files could not be written.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.check, name: .long(.literal("check")), placeholder: "check", help: .init(abstract: "A platform of the sweep, reports, or a check."))
                Command::Command.Option(\.into, name: .long(.literal("into")), placeholder: "directory", help: .init(abstract: "The directory to write (default: fixture)."))
                Command::Command.Flag(\.passing, name: .long(.literal("passing")), help: .init(abstract: "Write the package that does not fail."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                guard !check.isEmpty else { throw .configuration("--check names no check") }
                let kind = Rule::Rule.Sweep.Fixture(check: check)
                let fleet =
                    switch kind {
                    case .allocations, .hidden: "checkfleet"
                    case .reports: "reportfleet"
                    case .lint: "lintfleet"
                    case .tests, .build: "fleet"
                    }
                var shas: [(name: Swift.String, sha: Swift.String)] = []
                for name in kind.packages {
                    let unbuilt = name == Rule::Rule.Sweep.Fixture.unbuilt
                    let sha = try await Self.repository(
                        "\(into)/\(fleet)/\(name)",
                        earlier: unbuilt ? [] : kind.earlier,
                        files: unbuilt ? kind.unbuildable(broken: !passing) : kind.files(broken: !passing)
                    )
                    shas.append((name, sha))
                }
                if fleet == "checkfleet" || fleet == "reportfleet" {
                    for name in kind.packages {
                        let pinned = "\(into)/\(kind == .reports ? "reportpinned" : "pinned")/\(name)"
                        Rule.Application.Sweep.remove(pinned)
                        let end = Swift.ContinuousClock.now.advanced(by: .seconds(120))
                        let cloned = try await Rule.Application.Sweep.step(["git", "clone", "-q", "\(into)/\(fleet)/\(name)", pinned], until: end)
                        guard cloned.code == 0 else { throw .process("git could not copy \(name): \(cloned.err)") }
                    }
                }
                if kind == .allocations {
                    try Rule.Application.Compose.write(Self.inventory.serialize(), at: "\(into)/inventory.json")
                }
                for file in Self.work(shas: shas) {
                    try Rule.Application.Compose.write(file.json.serialize(), at: "\(into)/\(file.name)")
                }
                print("fixture: \(shas.map { "\($0.name) at \($0.sha)" }.joined(separator: ", ")) for the check \(check)")
            } catch {
                Console.Output.error("rule codes sweep fixture: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        static func repository(
            _ root: Swift.String,
            earlier: [(path: Swift.String, text: Swift.String)],
            files: [(path: Swift.String, text: Swift.String)]
        ) async throws(Rule::Rule.Error) -> Swift.String {
            Rule.Application.Sweep.remove(root)
            try Rule.Application.Compose.make(root)
            let end = Swift.ContinuousClock.now.advanced(by: .seconds(120))
            func git(_ command: [Swift.String]) async throws(Rule::Rule.Error) -> Swift.String {
                let ran = try await Rule.Application.Sweep.step(
                    ["git", "-C", root, "-c", "user.name=rule", "-c", "user.email=rule@rule.codes"] + command,
                    until: end
                )
                guard ran.code == 0 else { throw .process("git could not write \(root): \(ran.err)") }
                return ran.out
            }
            _ = try await git(["init", "-q", "-b", "main"])
            for (commit, message) in [(earlier, "Before the package that must fail"), (files, "The package that must fail")] where !commit.isEmpty {
                for file in commit {
                    let path = "\(root)/\(file.path)"
                    let folder = path.split(separator: "/", omittingEmptySubsequences: false).dropLast().joined(separator: "/")
                    try Rule.Application.Compose.make(folder)
                    try Rule.Application.Compose.write(file.text, at: path)
                }
                _ = try await git(["add", "-A"])
                _ = try await git(["commit", "-q", "-m", message])
            }
            return Swift.String(try await git(["rev-parse", "HEAD"]).filter { !$0.isWhitespace })
        }

        static var inventory: JSON {
            let row = JSON.object([
                ("repository", .string("\(Rule.organization)/\(Rule::Rule.Sweep.Fixture.name)")), ("readme", .string("E")),
            ])
            return .object([("placement", .array([row]))])
        }

        static func work(shas: [(name: Swift.String, sha: Swift.String)]) -> [(name: Swift.String, json: JSON)] {
            let names = JSON.array(shas.map { .string($0.name) })
            let heads = shas.map { package in
                JSON.object([("name", .string(package.name)), ("owner", .string(Rule.organization)), ("sha", .string(package.sha))])
            }
            let graph = shas.map { package in
                JSON.object([
                    ("name", .string(package.name)), ("sha", .string(package.sha)), ("class", .string("")), ("platforms", .string("")),
                    ("target", .string("")), ("files", .number(2)), ("dependencies", .array([])), ("nested", .array([])), ("outside", .array([])),
                ])
            }
            let part = JSON.object([("id", "fixture"), ("members", names), ("tested", names)])
            let shards = JSON.object([("shards", .array([names])), ("keys", .object([]))])
            return [
                ("heads.json", .array(heads)),
                ("graph.json", .array(graph)),
                ("plan.json", .object([("parts", .array([part]))])),
                ("checks.json", shards),
                ("lint.json", shards),
                ("hidden.json", shards),
            ]
        }
    }
#endif
