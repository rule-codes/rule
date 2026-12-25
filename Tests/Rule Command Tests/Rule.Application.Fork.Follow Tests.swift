#if Command
    import File_System
    import Rule
    import Rule_Composition
    import Testing

    @testable import Rule_Command

    @Suite(.timeLimit(.minutes(1))) struct `Rule.Application.Fork.Follow Tests` {
        struct Fixture {
            let root: File.Directory
            let upstream: Swift.String
            let fork: Swift.String

            static let manifest = """
                // swift-tools-version: 6.0
                import PackageDescription
                let package = Package(name: "box", targets: [.target(name: "Box"), .testTarget(name: "BoxTests")])

                """

            init() async throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-fork-follow-tests", key: "", suffix: "")
                root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-fork-follow-tests-"))
                upstream = "\(root.path)/upstream"
                fork = "\(root.path)/fork"
                try Rule.Application.Compose.make(upstream)
                try await git(["init", "--quiet", "--initial-branch", "main"], at: upstream)
                for version in ["0.9.0", "1.0.0"] {
                    try write(["Package.swift": Self.manifest, "Sources/Box/A.swift": version, "Sources/Box/B.swift": "1", "Tests/BoxTests/A.swift": version], at: upstream)
                    try await commit(version, at: upstream)
                    try await git(["tag", version], at: upstream)
                }
                try await git(["clone", "--quiet", "--no-tags", upstream, fork], at: "\(root.path)")
                try await git(["remote", "set-url", "origin", "https://github.com/rule-forks/outside-box"], at: fork)
                try write(["Package.swift": Self.manifest + "// the fork's\n", "Sources/Box/A.swift": "own"], at: fork)
                try await commit("Give Box 1.0.0", at: fork)
                let changed = Self.manifest.replacing(".target(name: \"Box\")", with: ".target(name: \"Box\"), .target(name: \"New\")")
                try write(["Package.swift": changed, "Sources/Box/A.swift": "2", "Sources/Box/B.swift": "2", "Sources/New/N.swift": "1", "Tests/BoxTests/A.swift": "2"], at: upstream)
                try await commit("1.1.0", at: upstream)
                try await git(["tag", "--annotate", "--message", "1.1.0", "v1.1.0"], at: upstream)
                let row = #"{"repository":"rule-forks/outside-box","class":"fork","upstream":"\#(upstream)","matches":"1.0.0"}"#
                try Rule.Application.Compose.write(#"{"placement":[\#(row)]}"#, at: "\(root.path)/placement.json")
            }

            func write(_ files: [Swift.String: Swift.String], at directory: Swift.String) throws {
                for (path, text) in files {
                    try Rule.Application.Compose.make("\(directory)/\(path.split(separator: "/").dropLast().joined(separator: "/"))")
                    try Rule.Application.Compose.write(text, at: "\(directory)/\(path)")
                }
            }

            func commit(_ message: Swift.String, at directory: Swift.String) async throws {
                try await git(["add", "--all"], at: directory)
                try await git(["commit", "--quiet", "--message", message], at: directory)
            }

            @discardableResult
            func git(_ arguments: [Swift.String], at directory: Swift.String) async throws -> Swift.String {
                let identity = ["-c", "user.name=Rule Tests", "-c", "user.email=workspace@swift.institute"]
                let result = try await Rule.Application.Sweep.Lint.run(["git", "-C", directory] + identity + arguments)
                #expect(result.code == 0, "git \(arguments): \(result.err)")
                return result.out.split(separator: "\n").joined(separator: "\n")
            }

            func follow(_ tag: Swift.String) async throws -> [Swift.String] {
                try await git(["config", "user.name", "Rule Tests"], at: fork)
                try await git(["config", "user.email", "workspace@swift.institute"], at: fork)
                return try await Rule.Application.Fork.Follow(tag: tag, work: "\(root.path)/work", inventory: "\(root.path)/placement.json").follow(fork)
            }

            func text(_ path: Swift.String) -> Swift.String? { Rule.CI.Command.text(atPath: "\(fork)/\(path)") }

            func refused(_ tag: Swift.String, saying words: Swift.String) async throws {
                let before = try await git(["for-each-ref"], at: fork)
                let error = await #expect(throws: Rule.Error.self) { try await follow(tag) }
                #expect(error.map { "\($0)".contains(words) } == true, "\(tag): \(Swift.String(describing: error))")
                #expect(try await git(["for-each-ref"], at: fork) == before)
            }
        }

        @Test func `a new tag gives the upstream's tests and unchanged sources, the fork's own sources, and one merge commit on both histories`() async throws {
            let fixture = try await Fixture()
            defer { try? fixture.root.delete.recursive() }
            let head = try await fixture.git(["rev-parse", "HEAD"], at: fixture.fork)
            let tagged = try await fixture.git(["rev-parse", "v1.1.0^{commit}"], at: fixture.upstream)
            let lines = try await fixture.follow("1.1.0")
            #expect(fixture.text("Tests/BoxTests/A.swift") == "2")
            #expect(fixture.text("Sources/Box/A.swift") == "own")
            #expect(fixture.text("Sources/Box/B.swift") == "2")
            #expect(fixture.text("Sources/New/N.swift") == "1")
            #expect(fixture.text("Package.swift") == Fixture.manifest + "// the fork's\n")
            #expect(try await fixture.git(["rev-parse", "HEAD^1", "HEAD^2"], at: fixture.fork) == "\(head)\n\(tagged)")
            #expect(try await fixture.git(["status", "--porcelain"], at: fixture.fork).isEmpty)
            #expect(try await fixture.git(["tag"], at: fixture.fork).isEmpty)
            #expect(try await fixture.git(["for-each-ref", "refs/rule"], at: fixture.fork).isEmpty)
            #expect(lines.contains("  target New: added"))
            #expect(lines.contains("  Sources/Box/A.swift"))
            #expect(lines.contains { $0.contains("state \(tagged) in census as the baseline of the version 1.1.0") })
            let after = try await fixture.git(["rev-parse", "HEAD"], at: fixture.fork)
            #expect(try await fixture.follow("v1.1.0").contains { $0.hasSuffix("no commit was made") })
            #expect(try await fixture.git(["rev-parse", "HEAD"], at: fixture.fork) == after)
        }

        @Test func `a checkout that is not clean, a tag the upstream has not and a tag that is not newer are refused`() async throws {
            let fixture = try await Fixture()
            defer { try? fixture.root.delete.recursive() }
            try await fixture.refused("1.2.0", saying: "has no tag 1.2.0")
            try await fixture.refused("0.9.0", saying: "0.9.0 is not newer")
            try await fixture.refused("v1.0.0", saying: "v1.0.0 is not newer")
            try fixture.write(["Sources/Box/C.swift": "1"], at: fixture.fork)
            try await fixture.refused("1.1.0", saying: "is not clean")
        }

        @Test func `a pre-release is older than its release, and a number is compared as a number`() {
            typealias Follow = Rule.Application.Fork.Follow
            #expect(!Follow.isNewer("2.0.0-beta.1", than: "2.0.0"))
            #expect(Follow.isNewer("v1.10.0", than: "1.9.3"))
            #expect(Follow.isNewer("1.2", than: "1.1"))
        }
    }
#endif
