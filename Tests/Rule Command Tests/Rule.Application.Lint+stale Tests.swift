#if Command
    import File_System
    import Git
    import Git_Client
    import Process
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Lint {
        @Suite struct `Stale Test` {
            struct Fixture {
                let root: File.Directory
                let checkout: File.Path
                let older: Git.Object.ID
                let newer: Git.Object.ID

                init() throws {
                    let anchor = try File.Path.Temporary.deterministic(prefix: "rule-stale-tests", key: "", suffix: "")
                    root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-stale-tests-"))
                    let upstream = File.Path("\(root.path)/upstream")
                    checkout = File.Path("\(root.path)/checkout")
                    let git = Git.Client()
                    try git.initialize(at: upstream, worktree: .created)
                    try Self.run(["symbolic-ref", "HEAD", "refs/heads/main"], at: upstream)
                    try Self.run(["commit", "--allow-empty", "--quiet", "--message", "older"], at: upstream)
                    older = try git.head(at: upstream)
                    try Self.run(["commit", "--allow-empty", "--quiet", "--message", "newer"], at: upstream)
                    newer = try git.head(at: upstream)
                    try Self.run(["clone", "--quiet", "\(upstream)", "\(checkout)"], at: File.Path("\(root.path)"))
                    try File.Directory(File.Path("\(checkout)/.build/release")).create.recursive()
                }

                var executable: File.Path {
                    File.Path("\(checkout)/.build/release/rule")
                }

                static func run(_ arguments: [Swift.String], at directory: File.Path) throws {
                    let output = try Process.Spawn.run(
                        .init(
                            executable: Git.Client.installed,
                            arguments: ["-c", "user.name=Rule Tests", "-c", "user.email=workspace@swift.institute"] + arguments,
                            stdout: .pipe,
                            stderr: .pipe,
                            directory: directory
                        )
                    )
                    #expect(output.status == .exited(code: 0), "git \(arguments)")
                }
            }

            @Test func `an executable built from an older commit than origin/main says so in one line`() throws {
                let fixture = try Fixture()
                defer { try? fixture.root.delete.recursive() }
                let line = Rule.Application.Lint.stale(
                    built: fixture.older.rawValue,
                    executable: fixture.executable,
                    git: Git.Client()
                )
                #expect(line?.contains(Swift.String("\(fixture.older)".prefix(12))) == true)
                #expect(line?.contains(Swift.String("\(fixture.newer)".prefix(12))) == true)
                #expect(line?.contains("1 commit behind") == true)
            }

            @Test func `an executable built at origin/main says nothing`() throws {
                let fixture = try Fixture()
                defer { try? fixture.root.delete.recursive() }
                let line = Rule.Application.Lint.stale(
                    built: fixture.newer.rawValue,
                    executable: fixture.executable,
                    git: Git.Client()
                )
                #expect(line == nil)
            }

            @Test func `an executable outside a checkout says nothing`() throws {
                let fixture = try Fixture()
                defer { try? fixture.root.delete.recursive() }
                let outside = File.Path("\(fixture.root.path)/bin")
                try File.Directory(outside).create.recursive()
                let line = Rule.Application.Lint.stale(
                    built: fixture.older.rawValue,
                    executable: File.Path("\(outside)/rule"),
                    git: Git.Client()
                )
                #expect(line == nil)
                #expect(Rule.Application.Lint.stale(built: "", executable: fixture.executable, git: Git.Client()) == nil)
            }
        }
    }
#endif
