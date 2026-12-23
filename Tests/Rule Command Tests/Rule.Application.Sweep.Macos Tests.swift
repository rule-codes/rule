#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Macos {
        @Suite struct Test {
            @Test
            func `the repositories of only are the words that are owner and name`() {
                #expect(Rule.Application.Sweep.Macos.repositories("rule-codes/postgresql@main --traits PostgresNIO a/b") == ["rule-codes/postgresql", "a/b"])
            }

            @Test
            func `pkg builds every trait unless its arguments name traits`() {
                #expect(Rule.Application.Sweep.Macos.test("a/b@v1").arguments == ["--enable-all-traits"])
                let named = Rule.Application.Sweep.Macos.test("a/b --traits X --filter Y")
                #expect(named.value == "a/b")
                #expect(named.arguments == ["--traits", "X", "--filter", "Y"])
            }

            @Test
            func `a ref is a branch or tag by name, else a commit of 7 to 40 hex digits`() {
                #expect(Rule.Application.Sweep.Macos.reference("a/b", named: { _ in false }).reference == .main)
                #expect(Rule.Application.Sweep.Macos.reference("a/b@main", named: { _ in false }).reference == .named("main"))
                #expect(Rule.Application.Sweep.Macos.reference("a/b@abc1234", named: { _ in false }).reference == .commit("abc1234"))
                #expect(Rule.Application.Sweep.Macos.reference("a/b@abc1234", named: { _ in true }).reference == .named("abc1234"))
                #expect(Rule.Application.Sweep.Macos.reference("a/b@", named: { _ in false }).refused == "no ref after @")
                #expect(Rule.Application.Sweep.Macos.reference("ab", named: { _ in false }).refused == "not owner/repo")
                #expect(Rule.Application.Sweep.Macos.reference("a/b@x..y", named: { _ in false }).reference == nil)
            }

            @Test
            func `the summary keeps the marked lines, the failed expectations and the error lines`() {
                let log = """
                    rule-codes/byte abc1234
                    noise
                    /w/src/byte/Sources/A.swift:3:4: error: cannot find 'x' in scope
                    Test run with 12 tests in 3 suites failed after 1.0 seconds with 1 issue.
                    Expectation recorded an issue at A.swift:9
                      first
                    """
                let summary = Rule.Application.Sweep.Macos.summary(of: log)
                #expect(summary.contains("rule-codes/byte abc1234\n"))
                #expect(summary.contains("Test run with 12 tests"))
                #expect(!summary.contains("noise"))
                #expect(summary.contains("----- failed expectations -----\nExpectation recorded an issue at A.swift:9\n  first\n"))
                #expect(summary.hasSuffix("----- error lines -----\n/w/src/byte/Sources/A.swift:3:4: error: cannot find 'x' in scope\n"))
                #expect(Rule.Application.Sweep.Macos.errors(of: log, under: "/w/src") == ["byte/Sources/A.swift:3:4: error: cannot find 'x' in scope"])
                #expect(Rule.Application.Sweep.Macos.counts(of: log) == ["error lines: 1", "Test run with 12 tests"])
            }
        }
    }
#endif
