#if Command
    import File_System
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Macos {
        @Suite struct Test {
            @Test(.timeLimit(.minutes(1)))
            func `fork-surface compares the checkouts as cloned, then lints copies, and exits with the comparison`() async throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-macos-tests", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-macos-tests-"))
                defer { Rule.Application.Sweep.remove("\(root)") }
                for (surface, lint) in [(Swift.Int32(0), Swift.Int32(1)), (1, 0)] {
                    var log = Rule.Application.Sweep.Macos.Log(work: "\(root)")
                    var ran: [(program: [Swift.String], directory: Swift.String?)] = []
                    let code = try await Rule.Application.Sweep.Macos.surface(
                        of: [("rule-forks/a@main", "/src/a"), ("rule-forks/b", "/src/b")],
                        rule: "rule",
                        work: "\(root)",
                        found: "\(root)",
                        &log
                    ) { program, directory in
                        ran.append((program, directory))
                        if program.contains("surface") { return (surface, "", "") }
                        return (program.contains("lint") ? lint : 0, "", "")
                    }

                    #expect(code == surface)
                    let compared = try #require(ran.firstIndex { $0.program.contains("surface") })
                    #expect(ran[compared].program.suffix(2) == ["/src/a", "/src/b"])
                    let linted = ran.indices.filter { ran[$0].program.contains("--fix") }
                    #expect(linted.count == 2)
                    #expect(linted.allSatisfy { $0 > compared })
                    #expect(linted.compactMap { ran[$0].directory } == ["\(root)/lint/a", "\(root)/lint/b"])
                    #expect(log.text.contains("lint --fix on rule-forks/a@main: exit \(lint)"))
                }
            }

            @Test
            func `the repositories of only are the words that are owner and name`() {
                #expect(Rule.Application.Sweep.Macos.repositories("rule-codes/postgresql@main --traits PostgresNIO a/b") == ["rule-codes/postgresql", "a/b"])
            }

            @Test
            func `pkg builds every trait unless its arguments name traits`() {
                #expect(Rule.Application.Sweep.Macos.test("a/b@v1").arguments == ["--enable-all-traits"])
                #expect(Rule.Application.Sweep.Macos.test("rule-forks/b@v1").arguments == [])
                let named = Rule.Application.Sweep.Macos.test("a/b --traits X --filter Y")
                #expect(named.value == "a/b")
                #expect(named.arguments == ["--traits", "X", "--filter", "Y"])
            }

            @Test
            func `repeat is taken out of the arguments for swift test`() {
                let repeated = Rule.Application.Sweep.Macos.test("a/b@v1 --repeat 20")
                #expect(repeated.runs == 20)
                #expect(repeated.arguments == ["--enable-all-traits"])
                #expect(Rule.Application.Sweep.Macos.test("a/b").runs == 1)
            }

            @Test
            func `the tally names each failed test with the runs it failed in`() {
                let xctest = "Test Case '-[T.A testNow]' failed (0.001 seconds)."
                let swift = "✘ Test \"a sleep\" failed after 0.1 seconds with 1 issue.\n✘ Test run with 2 tests in 1 suite failed after 0.1 seconds with 1 issue."
                #expect(
                    Rule.Application.Sweep.Macos.tally([(1, xctest), (0, ""), (1, xctest + "\n" + swift)]) == [
                        "repeat: 2 of 3 runs failed",
                        "repeat: failed in 1 of 3 runs: \"a sleep\"",
                        "repeat: failed in 2 of 3 runs: -[T.A testNow]",
                    ]
                )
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

            @Test
            func `a run takes the newest earlier result with exactly its inputs, and none when an input differs`() throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-macos-tests", key: "", suffix: "")
                let results = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-macos-"))"
                defer { Rule.Application.Sweep.remove(results) }
                for (run, status, inputs) in [("9", 1, "commit a"), ("10", 0, "commit a"), ("11", 1, "commit b")] {
                    try Rule.Application.Compose.make("\(results)/\(run)")
                    try Rule.Application.Compose.write(inputs, at: "\(results)/\(run)/inputs.txt")
                    try Rule.Application.Compose.write("===== SUMMARY (pkg a/b, exit \(status)) =====\n", at: "\(results)/\(run)/summary.txt")
                }
                let found = try Rule.Application.Sweep.Macos.earlier("commit a", beside: "\(results)/12")
                #expect(found?.run == "results/10")
                #expect(found?.status == 0)
                #expect(try Rule.Application.Sweep.Macos.earlier("commit b", beside: "\(results)/12")?.status == 1)
                #expect(try Rule.Application.Sweep.Macos.earlier("commit c", beside: "\(results)/12") == nil)
            }
        }
    }
#endif
