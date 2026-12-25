#if Command
    import File_System
    import Git
    import Git_Client
    import Process
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Fork.Oracle {
        @Suite struct Test {
            @Test
            func `a clone laid again has the upstream's references, not those a failed test wrote`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-fork-oracle-tests", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-fork-oracle-tests-"))
                defer { try? root.delete.recursive() }
                let upstream = "\(root.path)/upstream"
                let clone = "\(root.path)/clone"
                let tests = "\(clone)/Tests/A Tests"
                try Rule.Application.Compose.make("\(upstream)/Tests/A Tests")
                for (file, text) in [
                    ("Package.swift", Self.manifest),
                    ("Tests/A Tests/A.swift", "import Testing\n"),
                    ("Tests/A Tests/B.swift", "import Testing\n"),
                    ("Tests/A Tests/reference.txt", "upstream\n"),
                ] {
                    try Rule.Application.Compose.write(text, at: "\(upstream)/\(file)")
                }
                for arguments in Self.commits { try Self.git(arguments, at: upstream) }

                #expect(try Rule.Application.Fork.Oracle.lay(upstream, at: "1.0.0", to: clone).map(\.name) == ["A Tests"])
                try Rule.Application.Compose.write("fork\n", at: "\(tests)/reference.txt")
                try Rule.Application.Compose.write("fork\n", at: "\(tests)/recorded.txt")

                _ = try Rule.Application.Fork.Oracle.lay(upstream, at: "1.0.0", to: clone, without: ["Tests/A Tests/B.swift"])
                #expect(Rule.CI.Command.text(atPath: "\(tests)/reference.txt") == "upstream\n")
                #expect(Rule.CI.Command.text(atPath: "\(tests)/recorded.txt") == nil)
                #expect(Rule.CI.Command.text(atPath: "\(tests)/A.swift") != nil)
                #expect(Rule.CI.Command.text(atPath: "\(tests)/B.swift") == nil)
                #expect(Rule.CI.Command.text(atPath: "\(tests)/RuleForkOracle.swift") != nil)
            }

            @Test
            func `a fork and an original of one name get a folder each, for the oracle and for the surface`() throws {
                let root = "/tmp/rule-fork-work-\(Swift.Int.random(in: 0..<1_000_000))"
                defer { Rule.Application.Sweep.remove(root) }
                for tool in ["oracle", "surface"] {
                    let folders = try ["rule-forks/swift-nio", "rule-forks/apple-swift-nio", "apple/swift-nio"].map {
                        try Rule.Application.Fork.work("\(root)/\(tool)", tool: tool, for: $0)
                    }
                    #expect(Swift.Set(folders).count == 3)
                }
            }

            @Test
            func `the fork's own test directory stays beside the upstream's`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-fork-oracle-tests", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-fork-oracle-own-"))
                defer { try? root.delete.recursive() }
                let upstream = "\(root.path)/upstream/Tests"
                let checkout = "\(root.path)/fork"
                let tests = "\(root.path)/package/Tests"
                for directory in ["\(upstream)/A Tests", "\(checkout)/Tests/A Tests", "\(checkout)/Tests/Fork Tests"] {
                    try Rule.Application.Compose.make(directory)
                }
                try Rule.Application.Compose.write("upstream\n", at: "\(upstream)/A Tests/A.swift")
                try Rule.Application.Compose.write("fork\n", at: "\(checkout)/Tests/A Tests/A.swift")
                try Rule.Application.Compose.write("own\n", at: "\(checkout)/Tests/Fork Tests/B.swift")

                let kept = try Rule.Application.Fork.Oracle.lay(
                    tests: upstream,
                    beside: ["Tests/A Tests", "Tests/Fork Tests"],
                    of: checkout,
                    into: tests
                )
                #expect(kept == ["Tests/Fork Tests"])
                #expect(Rule.CI.Command.text(atPath: "\(tests)/A Tests/A.swift") == "upstream\n")
                #expect(Rule.CI.Command.text(atPath: "\(tests)/Fork Tests/B.swift") == "own\n")
            }

            @Test
            func `a folder of test data is laid as folders, so that a test can list it`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-fork-oracle-tests", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-fork-oracle-data-"))
                defer { try? root.delete.recursive() }
                let upstream = "\(root.path)/upstream/Tests"
                let tests = "\(root.path)/package/Tests"
                try Rule.Application.Compose.make("\(upstream)/Fixtures/nested")
                try Rule.Application.Compose.write("data\n", at: "\(upstream)/Fixtures/nested/a.json")

                _ = try Rule.Application.Fork.Oracle.lay(tests: upstream, beside: [], of: "\(root.path)/fork", into: tests)
                for folder in ["Fixtures", "Fixtures/nested"] {
                    #expect(!File(try Rule.Application.Compose.path("\(tests)/\(folder)")).stat.isSymlink)
                }
                #expect(Rule.CI.Command.text(atPath: "\(tests)/Fixtures/nested/a.json") == "data\n")
            }

            @Test
            func `an upstream whose test files lie in Tests itself is laid too, with the fork's own directory beside them`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-fork-oracle-tests", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-fork-oracle-flat-"))
                defer { try? root.delete.recursive() }
                let upstream = "\(root.path)/upstream"
                let checkout = "\(root.path)/fork"
                let clone = "\(root.path)/clone"
                let tests = "\(root.path)/package/Tests"
                try Rule.Application.Compose.make("\(upstream)/Tests")
                try Rule.Application.Compose.make("\(checkout)/Tests/Own")
                try Rule.Application.Compose.write(
                    Self.manifest.replacing("name: \"A Tests\"", with: "name: \"A Tests\", path: \"Tests\""),
                    at: "\(upstream)/Package.swift"
                )
                try Rule.Application.Compose.write("import Testing\n", at: "\(upstream)/Tests/A.swift")
                try Rule.Application.Compose.write("own\n", at: "\(checkout)/Tests/Own/B.swift")
                for arguments in Self.commits { try Self.git(arguments, at: upstream) }

                #expect(try Rule.Application.Fork.Oracle.lay(upstream, at: "1.0.0", to: clone).map(\.name) == ["A Tests"])
                let kept = try Rule.Application.Fork.Oracle.lay(tests: "\(clone)/Tests", beside: ["Tests/Own"], of: checkout, into: tests)
                #expect(kept == ["Tests/Own"])
                #expect(Rule.CI.Command.text(atPath: "\(tests)/A.swift") == "import Testing\n")
                #expect(Rule.CI.Command.text(atPath: "\(tests)/RuleForkOracle.swift") != nil)
                #expect(Rule.CI.Command.text(atPath: "\(tests)/Own/B.swift") == "own\n")
            }

            @Test
            func `an upstream's test folder beside Tests is laid, and one deeper in another folder too`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-fork-oracle-tests", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-fork-oracle-beside-"))
                defer { try? root.delete.recursive() }
                let clone = "\(root.path)/clone"
                for (upstream, folder) in [("\(root.path)/beside", "ATests"), ("\(root.path)/deeper", "Code/ATests")] {
                    try Rule.Application.Compose.make("\(upstream)/\(folder)")
                    try Rule.Application.Compose.write(
                        Self.manifest.replacing("name: \"A Tests\"", with: "name: \"A Tests\", path: \"\(folder)\""),
                        at: "\(upstream)/Package.swift"
                    )
                    try Rule.Application.Compose.write("import Testing\n", at: "\(upstream)/\(folder)/A.swift")
                    for arguments in Self.commits { try Self.git(arguments, at: upstream) }
                }

                let laid = try Rule.Application.Fork.Oracle.lay("\(root.path)/beside", at: "1.0.0", to: clone)
                #expect(laid.map(\.directory) == ["ATests"])
                #expect(Rule.CI.Command.text(atPath: "\(clone)/ATests/RuleForkOracle.swift") != nil)
                let deeper = try Rule.Application.Fork.Oracle.lay("\(root.path)/deeper", at: "1.0.0", to: clone)
                #expect(deeper.map(\.directory) == ["Code/ATests"])
                #expect(Rule.CI.Command.text(atPath: "\(clone)/Code/ATests/RuleForkOracle.swift") != nil)
            }

            @Test
            func `an upstream's test directory outside Tests takes the place of the fork's, and the fork's sources stay beside it`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-fork-oracle-tests", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-fork-oracle-outside-"))
                defer { try? root.delete.recursive() }
                let upstream = "\(root.path)/upstream"
                let checkout = "\(root.path)/fork"
                let package = "\(root.path)/package"
                for (file, text) in [
                    ("\(upstream)/A/Sources/A.swift", "upstream\n"), ("\(upstream)/A/Tests/T.swift", "upstream\n"),
                    ("\(upstream)/A/B/Tests/T.swift", "upstream\n"), ("\(checkout)/A/Sources/A.swift", "fork\n"),
                    ("\(checkout)/A/Tests/T.swift", "fork\n"), ("\(checkout)/A/B/Sources/B.swift", "fork\n"),
                    ("\(checkout)/A/B/Tests/T.swift", "fork\n"),
                ] {
                    try Rule.Application.Compose.make(Swift.String(file[..<(file.lastIndex(of: "/") ?? file.endIndex)]))
                    try Rule.Application.Compose.write(text, at: file)
                }

                try Rule.Application.Fork.Oracle.lay(
                    "A",
                    of: checkout,
                    replacing: ["A/Tests", "A/B/Tests"],
                    from: upstream,
                    into: package
                )
                #expect(Rule.CI.Command.text(atPath: "\(package)/A/Sources/A.swift") == "fork\n")
                #expect(Rule.CI.Command.text(atPath: "\(package)/A/Tests/T.swift") == "upstream\n")
                #expect(Rule.CI.Command.text(atPath: "\(package)/A/B/Sources/B.swift") == "fork\n")
                #expect(Rule.CI.Command.text(atPath: "\(package)/A/B/Tests/T.swift") == "upstream\n")
            }

            @Test
            func `the fork's folder of headers stays in Tests, where the upstream's manifest declares no test target`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-fork-oracle-tests", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-fork-oracle-headers-"))
                defer { try? root.delete.recursive() }
                let upstream = "\(root.path)/upstream"
                let checkout = "\(root.path)/fork"
                let package = "\(root.path)/package"
                for directory in ["\(upstream)/Tests/ATests", "\(checkout)/Tests/ATests", "\(checkout)/Tests/Header", "\(checkout)/Tests/Own"] {
                    try Rule.Application.Compose.make(directory)
                }
                for (file, text) in [
                    ("\(upstream)/Package.swift", "// swift-tools-version: 6.0\nimport PackageDescription\nlet package = Package(name: \"a\")\n"),
                    ("\(upstream)/Tests/ATests/A.swift", "import Testing\n"),
                    (
                        "\(checkout)/Package.swift",
                        "// swift-tools-version: 6.0\nimport PackageDescription\n"
                            + "let package = Package(name: \"a\", targets: [.testTarget(name: \"ATests\"), .testTarget(name: \"Own\")])\n"
                    ),
                    ("\(checkout)/Tests/ATests/A.swift", "import Testing\n"),
                    ("\(checkout)/Tests/Header/A.h", "header\n"),
                    ("\(checkout)/Tests/Own/B.swift", "import Testing\n"),
                ] {
                    try Rule.Application.Compose.write(text, at: file)
                }
                for arguments in Self.commits { try Self.git(arguments, at: upstream) }

                let laid = try Rule.Application.Fork.Oracle.lay(
                    checkout,
                    with: upstream,
                    at: "1.0.0",
                    clone: "\(root.path)/clone",
                    into: package
                )
                #expect(laid.theirs == ["ATests"])
                #expect(laid.own == ["Tests/Own"])
                #expect(Rule.CI.Command.text(atPath: "\(package)/Tests/Header/A.h") == "header\n")
            }

            @Test(.timeLimit(.minutes(5)))
            func `an original without a test target gets the fork's targets of its own tests, and builds them against its own code`() async throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-fork-oracle-tests", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-fork-oracle-adopt-"))
                defer { try? root.delete.recursive() }
                let clone = "\(root.path)/clone"
                let checkout = "\(root.path)/fork"
                for directory in ["\(clone)/Sources/A", "\(clone)/Tests/Unit", "\(checkout)/Tests/Unit", "\(checkout)/Tests/Header", "\(checkout)/Tests/Own"] {
                    try Rule.Application.Compose.make(directory)
                }
                for (file, text) in [
                    (
                        "\(clone)/Package.swift",
                        "// swift-tools-version: 6.0\nimport PackageDescription\nlet package = Package(name: \"a\", targets: [.target(name: \"A\")])\n"
                    ),
                    ("\(clone)/Sources/A/A.swift", "let original = 1\n"),
                    ("\(clone)/Tests/Unit/A.swift", "import Testing\n@testable import A\n@Test func value() { #expect(original == 1) }\n"),
                    (
                        "\(checkout)/Package.swift",
                        "// swift-tools-version: 6.0\nimport PackageDescription\nlet package = Package(name: \"a\", targets: [.target(name: \"A\"), "
                            + ".testTarget(name: \"ATests\", dependencies: [\"A\"], path: \"Tests\", exclude: [\"Header\", \"Own\"], sources: [\"Unit\"], "
                            + "cSettings: [.headerSearchPath(\"Header\")]), .testTarget(name: \"Own\", dependencies: [\"A\"])])\n"
                    ),
                    ("\(checkout)/Tests/Header/A.h", "header\n"),
                    ("\(checkout)/Tests/Own/B.swift", "import Testing\n"),
                ] {
                    try Rule.Application.Compose.write(text, at: file)
                }

                try await Rule.Application.Fork.Oracle.adopt(["ATests"], of: checkout, into: clone)
                #expect(Rule.CI.Command.text(atPath: "\(clone)/Tests/Header/A.h") == "header\n")
                #expect(Rule.CI.Command.text(atPath: "\(clone)/Tests/Own/B.swift") == nil)
                let build = try await Rule.Application.Errors.Found.swift(["build", "--build-tests"], in: clone, isStamped: false)
                #expect(build.code == 0, "\(build.text)")
            }

            static let commits: [[Swift.String]] = [
                ["init", "-q", "-b", "main"],
                ["add", "."],
                ["-c", "user.name=t", "-c", "user.email=t@example.com", "-c", "commit.gpgsign=false", "commit", "-q", "-m", "one"],
                ["-c", "tag.gpgsign=false", "tag", "1.0.0"],
            ]

            static let manifest = """
                // swift-tools-version: 6.0
                import PackageDescription

                let package = Package(name: "a", targets: [.testTarget(name: "A Tests")])

                """

            static func git(_ arguments: [Swift.String], at directory: Swift.String) throws {
                let output = try Process.Spawn.run(
                    .init(executable: Git.Client.installed, arguments: ["-C", directory] + arguments, stdout: .pipe, stderr: .pipe)
                )
                guard case .exited(0) = output.status else {
                    throw Rule.Error.repository(Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self))
                }
            }
        }
    }
#endif
