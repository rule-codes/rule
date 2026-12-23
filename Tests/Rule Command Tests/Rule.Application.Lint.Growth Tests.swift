#if Command
    import File_System
    import Git
    import Git_Client
    import Rule
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Lint.Growth Tests` {
        struct Fixture {
            let root: File.Directory
            let checkout: File.Path

            init() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-growth-tests", key: "", suffix: "")
                root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-growth-tests-"))
                let upstream = File.Path("\(root.path)/upstream")
                checkout = File.Path("\(root.path)/checkout")
                try Git.Client().initialize(at: upstream, worktree: .created)
                try Rule.Application.Lint.Comparison.Test.Fixture.run(["symbolic-ref", "HEAD", "refs/heads/main"], at: upstream)
                try File.Directory(File.Path("\(upstream)/Sources/Core")).create.recursive()
                try Rule.Application.Lint.Comparison.Test.Fixture.write("let kept = 1\n\n", to: "Sources/Core/Kept.swift", in: upstream)
                try Rule.Application.Lint.Comparison.Test.Fixture.commit("start", at: upstream)
                try Rule.Application.Lint.Comparison.Test.Fixture.run(["clone", "--quiet", "\(upstream)", "\(checkout)"], at: File.Path("\(root.path)"))
            }

            func add(_ count: Swift.Int, to file: Swift.String, commit message: Swift.String? = nil) throws {
                let text = (0..<count).map { "let value\($0) = 1\n\n" }.joined()
                try Rule.Application.Lint.Comparison.Test.Fixture.write(text, to: file, in: checkout)
                if let message { try Rule.Application.Lint.Comparison.Test.Fixture.commit(message, at: checkout) }
            }

            func measure(
                of name: Swift.String = "rule-works/product",
                state: Rule.Application.Lint.Growth.Issue.State = .open
            ) async -> Rule.Application.Lint.Growth {
                let parts = name.split(separator: "/")
                return await Rule.Application.Lint.Growth.measure(
                    at: checkout,
                    of: .init(owner: Swift.String(parts[0]), name: Swift.String(parts[1])),
                    git: Git.Client(),
                    state: { _ in state }
                )
            }
        }

        @Test func `50 lines pass and 51 are red`() async throws {
            let fixture = try Fixture()
            defer { try? fixture.root.delete.recursive() }
            try fixture.add(50, to: "Sources/Core/More.swift", commit: "grow")
            #expect(await fixture.measure().failing.isEmpty)
            try fixture.add(51, to: "Sources/Core/More.swift", commit: "grow")
            let failing = await fixture.measure().failing
            #expect(failing.count == 1)
            #expect(failing.first?.contains("from 1 to 52 lines") == true)
        }

        @Test func `growth over two commits of one push is one growth`() async throws {
            let fixture = try Fixture()
            defer { try? fixture.root.delete.recursive() }
            try fixture.add(30, to: "Sources/Core/First.swift", commit: "one rule-codes/Issues#1")
            try fixture.add(30, to: "Sources/Core/Second.swift", commit: "two")
            let failing = await fixture.measure().failing
            #expect(failing.count == 1)
            #expect(failing.first?.split(separator: ";").count == 1)
        }

        @Test func `an open issue passes, a closed one is red and an unread one passes`() async throws {
            let fixture = try Fixture()
            defer { try? fixture.root.delete.recursive() }
            try fixture.add(60, to: "Sources/Core/More.swift", commit: "grow, as rule-codes/Issues#264.")
            #expect(await fixture.measure(state: .open) == .init())
            #expect(await fixture.measure(state: .closed).failing.first?.contains("closed issue") == true)
            let unread = await fixture.measure(state: .unread)
            #expect(unread.failing.isEmpty)
            #expect(unread.notes.first?.contains("was not read") == true)
        }

        @Test func `a new target, a renamed target and tests are not judged`() async throws {
            let fixture = try Fixture()
            defer { try? fixture.root.delete.recursive() }
            try File.Directory(File.Path("\(fixture.checkout)/Sources/Added")).create.recursive()
            try File.Directory(File.Path("\(fixture.checkout)/Tests/Core Tests")).create.recursive()
            try fixture.add(60, to: "Sources/Added/New.swift", commit: "add")
            try fixture.add(60, to: "Tests/Core Tests/More.swift", commit: "test")
            try Rule.Application.Lint.Comparison.Test.Fixture.run(["mv", "Sources/Core", "Sources/Renamed"], at: fixture.checkout)
            try Rule.Application.Lint.Comparison.Test.Fixture.commit("rename", at: fixture.checkout)
            #expect(await fixture.measure() == .init())
        }

        @Test func `uncommitted growth is red and outside the products it is a note`() async throws {
            let fixture = try Fixture()
            defer { try? fixture.root.delete.recursive() }
            try fixture.add(60, to: "Sources/Core/More.swift")
            #expect(await fixture.measure().failing.first?.contains("must name an issue") == true)
            #expect(await fixture.measure(of: "rule-codes/rule").failing.count == 1)
            let elsewhere = await fixture.measure(of: "rule-codes/async")
            #expect(elsewhere.failing.isEmpty)
            #expect(elsewhere.notes.first?.contains("note: [target growth]") == true)
        }

        @Test func `without origin main the growth is unmeasured`() async throws {
            let fixture = try Fixture()
            defer { try? fixture.root.delete.recursive() }
            try Rule.Application.Lint.Comparison.Test.Fixture.run(["update-ref", "-d", "refs/remotes/origin/main"], at: fixture.checkout)
            #expect(await fixture.measure().unread)
            #expect(await !fixture.measure(of: "rule-codes/async").unread)
        }
    }
#endif
