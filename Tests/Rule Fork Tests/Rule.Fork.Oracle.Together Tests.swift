#if Command
    import Rule
    import Rule_Fork
    import Testing

    @Suite struct `Rule.Fork.Oracle.Together Tests` {
        typealias Oracle = Rule.Fork.Oracle

        let tests = Oracle.Listing(tests: ["M.T/testA", "M.T/testB"])

        @Test func `the rounds count each test's failures and end once every sought test failed`() {
            var together = Oracle.Together(tests)
            #expect(!together.isOver(for: tests))
            together.take(reports: `Rule.Fork.Oracle.Load Tests`.report(failing: ["testA"]))
            #expect(!together.isOver(for: tests))
            #expect(together.isOver(for: .init(tests: ["M.T/testA"])))
            together.take(reports: `Rule.Fork.Oracle.Load Tests`.report(failing: ["testA", "testB"]))
            #expect(together.isOver(for: tests))
            #expect(together.failures(of: "M.T/testA") == 2)
            #expect(together.failures(of: "M.T/testB") == 1)
            #expect(together.rounds == 2)
        }

        @Test func `the rounds end at the most where a test never fails, and a spread of times alone is no failure`() {
            var together = Oracle.Together(tests)
            for _ in 0..<Oracle.Together.most {
                together.take(reports: `Rule.Fork.Oracle.Load Tests`.report(failing: ["testB"]), spread: ["T.testB"])
            }
            #expect(together.isOver(for: tests))
            #expect(together.failures(of: "M.T/testB") == 0)
        }
    }
#endif
