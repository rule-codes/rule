#if Command
    import File_System
    import Git
    import Git_Client
    import JSON
    import Rule
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Growth Tests` {
        typealias Fixture = `Rule.Application.Lint.Growth Tests`.Fixture

        func lines(
            _ fixture: Fixture,
            of name: Swift.String = "rule-works/product",
            at checkout: File.Path? = nil
        ) async throws -> [JSON] {
            let slug = try #require(Rule::Rule.Repository.Slug(name))
            return try await Rule.Application.Growth.lines(
                at: checkout ?? fixture.checkout,
                of: slug,
                git: Git.Client(),
                state: { issue, _ in issue.number == "1" ? .open : .closed }
            )
        }

        @Test func `the lines hold each target, each commit with what it grows and names, and the package last`() async throws {
            let fixture = try Fixture()
            defer { try? fixture.root.delete.recursive() }
            try fixture.add(3, to: "Sources/Core/More.swift", commit: "grow rule-codes/Issues#1 and rule-codes/Issues#2")
            try File.Directory(File.Path("\(fixture.checkout)/Tests/Core Tests")).create.recursive()
            try fixture.add(9, to: "Tests/Core Tests/More.swift", commit: "test rule-codes/Issues#1")
            let lines = try await lines(fixture)
            let head = try Git.Client().head(at: fixture.checkout)
            #expect(lines.first?.serialize() == #"{"target":"Core","lines":4}"#)
            #expect(lines.last?.serialize() == #"{"package":"product","targets":1,"commits":3,"judged":true,"allowance":50}"#)
            let commits = lines.filter { !$0["commit"].isNull }
            #expect(commits.map { Swift.String($0["commit"]) }.first == "\(head)")
            #expect(commits.map { $0["targets"].array?.count } == [0, 1, 1])
            #expect(commits.map { $0["parents"].array?.count } == [1, 1, 0])
            #expect(
                commits.map { $0["issues"].serialize() } == [
                    "[]", #"[{"issue":"rule-codes/Issues#1","state":"open"},{"issue":"rule-codes/Issues#2","state":"closed"}]"#, "[]",
                ]
            )
        }

        @Test func `where lint does not judge, no issue is read`() async throws {
            let fixture = try Fixture()
            defer { try? fixture.root.delete.recursive() }
            try fixture.add(3, to: "Sources/Core/More.swift", commit: "grow rule-codes/Issues#1")
            let lines = try await lines(fixture, of: "rule-codes/async")
            #expect(Swift.Bool(lines.last?["judged"] ?? .null) == false)
            #expect(lines.contains { $0["issues"].serialize() == #"[{"issue":"rule-codes/Issues#1","state":"unread"}]"# })
        }

        @Test func `the commit at the edge of a shallow clone is left out`() async throws {
            let fixture = try Fixture()
            defer { try? fixture.root.delete.recursive() }
            try fixture.add(3, to: "Sources/Core/More.swift", commit: "grow")
            try Rule.Application.Lint.Comparison.Test.Fixture.run(
                ["clone", "--quiet", "--depth", "1", "file://\(fixture.checkout)", "\(fixture.root.path)/shallow"],
                at: File.Path("\(fixture.root.path)")
            )
            let lines = try await lines(fixture, at: File.Path("\(fixture.root.path)/shallow"))
            #expect(lines.count == 2)
            #expect(lines.last.flatMap { Swift.Int($0["commits"]) } == 0)
        }

        @Test func `an issue that closed after the commit was open at it`() {
            let closed = Rule.Application.Lint.Growth.Issue.answer("closed\n1970-01-02T00:00:00Z\n")
            #expect(closed.state == .closed)
            #expect(closed.closed == 86_400)
            #expect(Rule.Application.Lint.Growth.Issue.answer("open\n").state == .open)
            #expect(Rule.Application.Lint.Growth.Issue.answer("").state == .unread)
            #expect(closed.state.standing(closed: closed.closed, at: 86_399) == .open)
            #expect(closed.state.standing(closed: closed.closed, at: 86_400) == .closed)
        }
    }
#endif
