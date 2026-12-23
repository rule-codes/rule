#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Linter_Rule_Testing
    import Testing

    @Suite struct `Lint.Rule.unfailing test Tests` {
        static func count(_ body: Swift::String) -> Swift::Int {
            let file = "Tests/Fixture Tests/Stack Tests.swift"
            let parsed = Lint.Source.parsed(from: "@Test func `a`() throws { \(body) }", file: Lint.Source.Name(file), path: Path::Path(stringLiteral: file))
            return Lint.Rule.`unfailing test`.observe(parsed, .warning).findings.count
        }

        @Test(arguments: [
            "#expect(1 + 1 == 2)", "#expect(Bool.self == Bool.self)", "#expect((value.count) == (value.count))",
            "_ = try #require(true)", "print(value)",
        ])
        func `an expectation that cannot fail does not count`(body: Swift::String) {
            #expect(Self.count(body) == 1)
        }

        @Test(arguments: [
            "#expect(isReady)", "#expect(make() == make())", "#expect(throws: Refusal.self) { try load() }",
            "Issue.record(\"no\")", "expectNoDifference(a, b)", "#expect(a == b)", "#expect(true); #expect(a == 1)",
        ])
        func `an expectation that can fail counts`(body: Swift::String) {
            #expect(Self.count(body) == 0)
        }

        @Test func `a helper in another file of the tests counts`() throws {
            let path = "Tests/Fixture Tests/Stack Tests.swift"
            let fixture = try Lint.Source.Fixture(files: [
                path: "@Test func `a`() { hold(1) }",
                "Tests/Fixture Tests/hold.swift": "func hold(_ value: Int) { inner(value) }\nfunc inner(_ value: Int) { #expect(value == 1) }",
            ])
            #expect(Lint.Rule.`unfailing test`.observe(fixture.parsed(path), .warning).findings.isEmpty)
        }
    }
#endif
