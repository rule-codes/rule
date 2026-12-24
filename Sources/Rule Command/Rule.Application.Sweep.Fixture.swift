#if Command
    package import Command
    import Console
    import JSON
    import Process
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
                    It writes heads.json, graph.json and plan.json (its part and its group are named fixture, and \
                    checks.json its shard 1) into --into, and the package must-fail into fleet/ (checkfleet/ and \
                    pinned/ for the check allocations) as a git checkout, so that rule codes sweep part, package and checks \
                    measure it as they measure a repository. The package fails for one stated reason: a failing test, \
                    a build error (embedded and the Apple device platforms) or an allocation over its limit \
                    (allocations). With --passing it does not fail, for a trial of the judgement. rule codes sweep \
                    judge reads what was measured. The exit status is 0, or 2 when the files could not be written.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.check, name: .long(.literal("check")), placeholder: "check", help: .init(abstract: "A platform of the sweep, or allocations."))
                Command::Command.Option(\.into, name: .long(.literal("into")), placeholder: "directory", help: .init(abstract: "The directory to write (default: fixture)."))
                Command::Command.Flag(\.passing, name: .long(.literal("passing")), help: .init(abstract: "Write the package that does not fail."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                guard !check.isEmpty else { throw .configuration("--check names no check") }
                let kind = Rule::Rule.Sweep.Fixture(check: check)
                let name = Rule::Rule.Sweep.Fixture.name
                let root = "\(into)/\(kind == .allocations ? "checkfleet" : "fleet")/\(name)"
                Rule.Application.Sweep.remove(root)
                for file in kind.files(broken: !passing) {
                    let path = "\(root)/\(file.path)"
                    let folder = path.split(separator: "/", omittingEmptySubsequences: false).dropLast().joined(separator: "/")
                    try Rule.Application.Compose.make(folder)
                    try Rule.Application.Compose.write(file.text, at: path)
                }
                let end = Swift.ContinuousClock.now.advanced(by: .seconds(120))
                let identity = ["-c", "user.name=rule", "-c", "user.email=rule@rule.codes"]
                for command in [["init", "-q", "-b", "main"], ["add", "-A"], identity + ["commit", "-q", "-m", "The package that must fail"]] {
                    let ran = try await Rule.Application.Sweep.step(["git", "-C", root] + command, until: end)
                    guard ran.code == 0 else { throw .process("git could not write \(root): \(ran.err)") }
                }
                let head = try await Rule.Application.Sweep.step(["git", "-C", root, "rev-parse", "HEAD"], until: end)
                guard head.code == 0 else { throw .process("git could not read \(root): \(head.err)") }
                let sha = Swift.String(head.out.filter { !$0.isWhitespace })
                if kind == .allocations {
                    let pinned = "\(into)/pinned/\(name)"
                    Rule.Application.Sweep.remove(pinned)
                    let cloned = try await Rule.Application.Sweep.step(["git", "clone", "-q", root, pinned], until: end)
                    guard cloned.code == 0 else { throw .process("git could not copy \(root): \(cloned.err)") }
                }
                for file in Self.work(sha: sha) {
                    try Rule.Application.Compose.write(file.json.serialize(), at: "\(into)/\(file.name)")
                }
                print("fixture: \(name) for the check \(check) at \(sha)")
            } catch {
                Console.Output.error("rule codes sweep fixture: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        static func work(sha: Swift.String) -> [(name: Swift.String, json: JSON)] {
            let name = JSON.string(Rule::Rule.Sweep.Fixture.name)
            let head = JSON.object([("name", name), ("owner", .string(Rule.organization)), ("sha", .string(sha))])
            let node = JSON.object([
                ("name", name), ("sha", .string(sha)), ("class", .string("")), ("platforms", .string("")), ("target", .string("")),
                ("files", .number(2)), ("dependencies", .array([])), ("nested", .array([])), ("outside", .array([])),
            ])
            let part = JSON.object([("id", "fixture"), ("members", .array([name])), ("tested", .array([name]))])
            return [
                ("heads.json", .array([head])),
                ("graph.json", .array([node])),
                ("plan.json", .object([("parts", .array([part]))])),
                ("checks.json", .object([("shards", .array([.array([name])]))])),
            ]
        }
    }
#endif
