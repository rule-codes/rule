#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Linter_Rule_Testing
    import Testing

    @Suite struct `Lint.Rule.test run trait Tests` {
        @Test(arguments: [
            ("@Suite(.timeLimit(.minutes(1))) struct A {}", "@Suite struct A {}"),
            ("@Test(.timeLimit(.minutes(1)), arguments: [1]) func a(b: Int) {}", "@Test(arguments: [1]) func a(b: Int) {}"),
            ("@Test(.tags(.x), .timeLimit(.minutes(1))) func a() {}", "@Test(.tags(.x)) func a() {}"),
            ("@Test(.serialized, .timeLimit(.minutes(1)), .bug(id: 1))\nfunc a() {}", "@Test(.serialized, .bug(id: 1))\nfunc a() {}"),
        ])
        func `the repair takes the time limit out and nothing else`(old: Swift::String, new: Swift::String) {
            let path: Lint.Source.Path = "Tests/Fixture Tests/Stack Tests.swift"
            let parsed = Lint.Source.parsed(from: old, file: "Tests/Fixture Tests/Stack Tests.swift", path: path)
            #expect(Lint.Rule.`test run trait`.repair(parsed) == .edits([.rewrite(path: path, contents: new)]))
        }

        @Test func `serialized is for a person to take out`() {
            let parsed = Lint.Source.parsed(
                from: "@Suite(.serialized) struct A {}",
                file: "Tests/Fixture Tests/A Tests.swift",
                path: "Tests/Fixture Tests/A Tests.swift"
            )
            #expect(Lint.Rule.`test run trait`.repair(parsed) == .unchanged)
        }
    }
#endif
