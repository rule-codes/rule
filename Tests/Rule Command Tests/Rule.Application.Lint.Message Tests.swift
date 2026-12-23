#if Command
    import File_System
    import Git
    import Git_Client
    import Process
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Lint {
        @Suite struct `Message Test` {
            static func run(_ arguments: [Swift.String], at directory: File.Path) throws {
                let output = try Process.Spawn.run(
                    .init(
                        executable: Git.Client.installed,
                        arguments: ["-c", "user.name=Rule Tests", "-c", "user.email=tests@example.com"] + arguments,
                        stdout: .pipe,
                        stderr: .pipe,
                        directory: directory
                    )
                )
                #expect(output.status == .exited(code: 0), "git \(arguments)")
            }

            @Test func `only the commits that are not on the remote are read`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-message-tests", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-message-tests-"))
                defer { try? root.delete.recursive() }
                let upstream = File.Path("\(root.path)/upstream")
                let checkout = File.Path("\(root.path)/checkout")
                let git = Git.Client()
                try git.initialize(at: upstream, worktree: .created)
                try Self.run(["symbolic-ref", "HEAD", "refs/heads/main"], at: upstream)
                let long = Swift.String(repeating: "x", count: 73)
                try Self.run(["commit", "--allow-empty", "--quiet", "--message", long], at: upstream)
                try Self.run(["clone", "--quiet", "\(upstream)", "\(checkout)"], at: File.Path("\(root.path)"))
                #expect(Rule.Application.Lint.Message.unpushed(at: checkout, git: git).isEmpty)
                try Self.run(["commit", "--allow-empty", "--quiet", "--message", "fine\n\nbody"], at: checkout)
                try Self.run(["commit", "--allow-empty", "--quiet", "--message", long], at: checkout)
                let lines = Rule.Application.Lint.Message.unpushed(at: checkout, git: git)
                #expect(lines.count == 1)
                #expect(lines.first?.contains("73 characters") == true)
                #expect(lines.first?.contains(Swift.String("\(try git.head(at: checkout))".prefix(12))) == true)
            }

            @Test func `a subject of 72 characters and a body of five lines pass`() {
                let subject = Swift.String(repeating: "x", count: 72)
                #expect(Rule.Application.Lint.Message.faults(in: subject + "\n\n1\n2\n3\n4\n5\n").isEmpty)
            }

            @Test func `a long subject, a second line and a long body are each a fault`() {
                #expect(Rule.Application.Lint.Message.faults(in: Swift.String(repeating: "x", count: 73)).count == 1)
                #expect(Rule.Application.Lint.Message.faults(in: "subject\nbody").count == 1)
                #expect(Rule.Application.Lint.Message.faults(in: "subject\n\n1\n2\n3\n4\n5\n6").count == 1)
            }
        }
    }
#endif
