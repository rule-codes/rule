#if Command
    import File_System
    import Git
    import JSON
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Push {
        @Suite struct Test {
            @Test
            func `each organization's token is read from its own variable`() {
                #expect(Rule.Application.Sweep.Push.variable("rule-codes") == "PUSH_TOKEN_RULE_CODES")
                #expect(Rule.Application.Sweep.Push.variable("rule-interfaces") == "PUSH_TOKEN_RULE_INTERFACES")
            }

            static func git(_ arguments: [Swift.String], at directory: Swift.String) async throws -> Swift.String {
                let run = try await Rule.Application.Sweep.Lint.run(["git", "-C", directory] + arguments)
                #expect(run.code == 0, "git \(arguments.joined(separator: " ")): \(run.err)")
                return run.out.split(separator: "\n").first.map(Swift.String.init) ?? ""
            }

            static func remote(_ name: Swift.String, site: Swift.String, scratch: Swift.String) async throws -> Swift.String {
                let source = "\(scratch)/\(name)"
                try Rule.Application.Compose.make(source)
                _ = try await git(["init", "-q", "-b", "main"], at: source)
                try Rule.Application.Compose.write("first\n", at: "\(source)/Fixture.txt")
                _ = try await git(["add", "-A"], at: source)
                _ = try await git(["-c", "user.name=t", "-c", "user.email=t@t", "commit", "-qm", "first"], at: source)
                let bare = "\(site)/rule-codes/\(name)"
                try Rule.Application.Compose.make(bare)
                _ = try await git(["init", "-q", "--bare", "-b", "main"], at: bare)
                _ = try await git(["push", "-q", bare, "main"], at: source)
                return try await git(["rev-parse", "HEAD"], at: source)
            }

            @Test(.timeLimit(.minutes(1)))
            func `a kept change is pushed where main stands at its head, and left where main moved`() async throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-push-tests", key: "", suffix: "")
                let root = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-push-"))"
                defer { Rule.Application.Sweep.remove(root) }
                let site = "\(root)/site"
                let work = "\(root)/work"
                try Rule.Application.Compose.make("\(work)/patches")
                let a = try await Self.remote("a", site: site, scratch: "\(root)/scratch")
                let b = try await Self.remote("b", site: site, scratch: "\(root)/scratch")
                let patch = """
                    diff --git a/Fixture.txt b/Fixture.txt
                    --- a/Fixture.txt
                    +++ b/Fixture.txt
                    @@ -1 +1 @@
                    -first
                    +fixed

                    """
                try Rule.Application.Compose.write(patch, at: "\(work)/patches/a.patch")
                try Rule.Application.Compose.write(patch, at: "\(work)/patches/b.patch")
                try Rule.Application.Compose.write("moved\n", at: "\(root)/scratch/b/Fixture.txt")
                _ = try await Self.git(["-c", "user.name=t", "-c", "user.email=t@t", "commit", "-qam", "moved"], at: "\(root)/scratch/b")
                _ = try await Self.git(["push", "-q", "\(site)/rule-codes/b", "main"], at: "\(root)/scratch/b")
                try Rule.Application.Compose.write(
                    """
                    {"name":"a","sha":"\(a)","tool":"fix","verdict":"kept"}
                    {"name":"b","sha":"\(b)","tool":"fix","verdict":"kept"}
                    {"name":"c","sha":"\(b)","tool":"fix","verdict":"discarded"}

                    """,
                    at: "\(work)/harness-p.jsonl"
                )

                var command = Rule.Application.Sweep.Push(work: work, site: "file://\(site)")
                try await command.run()

                let lines = try Rule.Application.Sweep.lines("\(work)/pushed.jsonl")
                #expect(lines.map { Swift.String($0["name"]) } == ["a", "b"])
                #expect(Swift.String(lines[0]["outcome"]) == "pushed")
                let main = try await Self.git(["rev-parse", "main"], at: "\(site)/rule-codes/a")
                #expect(Swift.String(lines[0]["commit"]) == main)
                #expect(try await Self.git(["show", "main:Fixture.txt"], at: "\(site)/rule-codes/a") == "fixed")
                #expect(try await Self.git(["rev-parse", "main^"], at: "\(site)/rule-codes/a") == a)
                #expect(Swift.String(lines[1]["outcome"]) == "left")
                #expect(Swift.String(lines[1]["reason"]).hasPrefix("main moved from \(b.prefix(7)) to "))
                #expect(try await Self.git(["show", "main:Fixture.txt"], at: "\(site)/rule-codes/b") == "moved")
            }
        }
    }
#endif
