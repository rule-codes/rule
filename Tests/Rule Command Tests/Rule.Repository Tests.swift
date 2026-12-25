#if Command
    import File_System
    import Git
    import Git_Client
    import Lint
    import Lint_Place
    import Lint_Rule
    import Linter_Rule_Rules
    import Process
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Repository {
        @Suite struct Test {
            static let moved = Rule.Inventory(rows: [
                .init(repository: .init(owner: "rule-works", name: "coordination"), kind: "product"),
                .init(repository: .init(owner: "rule-codes", name: "rule"), kind: "composition"),
            ])

            static let manifest =
                "let package = Package(name: \"coordination\", dependencies: ["
                + ".package(url: \"https://github.com/rule-interfaces/sync\", branch: \"main\")])"

            static func foreign(_ repository: Rule.Repository.Slug, _ standing: Rule.Repository.Standing) -> Swift.Int? {
                let coordinate = Rule.Repository.Coordinate(repository, kind: Rule.Kind(name: standing.kind))
                let rule = Lint.Rule.Bundle.rule.located(in: coordinate, standing: standing)
                    .first { $0.rule.id.underlying == "foreign package" }?.rule
                return rule?.observe(Lint.Source.parsed(from: Self.manifest, file: "Package.swift"), .error).findings.count
            }

            @Test func `a checkout whose origin names the old owner lints under the owner the inventory holds`() throws {
                let origin = try Rule.Repository.origin("https://github.com/rule-codes/coordination.git")
                let (repository, line) = try Rule.Repository.present(origin, in: Self.moved)
                #expect(repository == .init(owner: "rule-works", name: "coordination"))
                #expect(line?.contains("under rule-works, so it lints as rule-works/coordination") == true)
                let (standing, _) = Rule.Application.Lint.standing(of: "\(repository)", in: Self.moved, stated: "")
                #expect(standing.kind == "product")
                #expect(Self.foreign(repository, standing) == 0)
                let (old, _) = Rule.Application.Lint.standing(of: "\(origin)", in: Self.moved, stated: "")
                #expect(Self.foreign(origin, old) == 1)
            }

            @Test func `a repository the inventory holds under its origin's owner lints as it is, with no line`() throws {
                let (repository, line) = try Rule.Repository.present(.init(owner: "rule-codes", name: "rule"), in: Self.moved)
                #expect(repository == .init(owner: "rule-codes", name: "rule"))
                #expect(line == nil)
                let (unknown, none) = try Rule.Repository.present(.init(owner: "coenttb", name: "acme"), in: Self.moved)
                #expect(unknown == .init(owner: "coenttb", name: "acme"))
                #expect(none == nil)
            }

            @Test(arguments: ["apple-swift-nio", "swift-nio"])
            func `a checkout of an original is never taken for the fork of it, which may have the same name`(name: Swift.String) throws {
                let fork = Rule.Repository.Slug(owner: "rule-forks", name: name)
                let inventory = Rule.Inventory(rows: [.init(repository: fork, kind: "fork", upstream: "https://github.com/apple/swift-nio")])
                let original = Rule.Repository.Slug(owner: "apple", name: "swift-nio")
                #expect(try Rule.Repository.present(original, in: inventory).repository == original)
                #expect(try Rule.Repository.present(fork, in: inventory).repository == fork)
                #expect(try Rule.Repository.present(.init(owner: "coenttb", name: name), in: inventory).repository == fork)
            }

            @Test func `a name the inventory holds under two owners is an error that names both`() {
                let twice = Rule.Inventory(rows: [
                    .init(repository: .init(owner: "rule-works", name: "census"), kind: "product"),
                    .init(repository: .init(owner: "rule-codes", name: "census"), kind: "product"),
                ])
                #expect {
                    _ = try Rule.Repository.present(.init(owner: "coenttb", name: "census"), in: twice)
                } throws: { error in
                    "\(error)".contains("rule-codes/census, rule-works/census")
                }
            }

            @Test func `a checkout with an insteadOf rewrite lints under its real owner`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-repository-tests", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-repository-tests-"))
                defer { try? root.delete.recursive() }
                let checkout = File.Path("\(root.path)/checkout")
                let git = Git.Client()
                try git.initialize(at: checkout, worktree: .created)
                try Self.run(["remote", "add", "origin", "https://github.com/rule-codes/rule"], at: checkout)
                try Self.run(["config", "url.\(root.path)/mirrors/.insteadOf", "https://github.com/rule-codes/"], at: checkout)
                let remote = try git.remote("origin", at: checkout)
                #expect(remote == "\(root.path)/mirrors/rule")
                let origin = try Rule.Repository.origin(remote)
                #expect(origin == .init(owner: "mirrors", name: "rule"))
                let (repository, line) = try Rule.Repository.present(origin, in: Self.moved)
                #expect(repository == .init(owner: "rule-codes", name: "rule"))
                #expect(line != nil)
            }

            static func run(_ arguments: [Swift.String], at directory: File.Path) throws {
                let output = try Process.Spawn.run(
                    .init(
                        executable: Git.Client.installed,
                        arguments: ["-C", "\(directory)"] + arguments,
                        stdout: .pipe,
                        stderr: .pipe
                    )
                )
                guard case .exited(0) = output.status else {
                    throw Rule.Error.repository(Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self))
                }
            }
        }
    }
#endif
