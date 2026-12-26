#if Command
    import Rule
    import Testing

    @testable import Rule_Composition

    @Suite struct `Rule.Composition.Log.unexplained Tests` {
        typealias Log = Rule.Composition.Log

        static let passed = "✔ Test run with 84 tests in 1 suite passed after 0.003 seconds."

        @Test(arguments: [
            "Line 18: xmlParseEntityRef: no name", "Line 6: Unescaped '<' not allowed in attributes values", "Line 50: attributes construct error",
        ])
        func `the parser's error is named, also in the middle of another line`(error: Swift.String) {
            let named = "a report file could not be read: error: \(error)"
            #expect(Log.unexplained(in: "error: \(error)\n\(Self.passed)\n") == named)
            #expect(Log.unexplained(in: "✔ Test a() passed af\u{1B}[31merror: \u{1B}[0m\(error)\n\(Self.passed)\n") == named)
        }

        @Test func `a log that names nothing says so, and its last line is no reason`() {
            #expect(Log.unexplained(in: Self.passed) == "no reason was found in its log")
            #expect(Log.unexplained(in: "error: Line of text\n\(Self.passed)") == "no reason was found in its log")
        }

        @Test func `the parser's error excuses no run, beside a failed test or alone`() {
            let error = "error: Line 18: xmlParseEntityRef: no name\n"
            #expect(!Log.passed(exit: 1, error + "✘ Test a() failed after 0.1 seconds with 1 issue.\n✘ Test run with 1 test in 1 suite failed after 0.1 seconds with 1 issue."))
            #expect(!Log.passed(exit: 1, error + Self.passed))
        }
    }
#endif
