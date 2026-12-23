#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Failures {
        @Suite struct Test {
            @Test(arguments: [
                "✘ Test one() recorded an issue at A.swift:3:9", "/w/A.swift:3:9: error: cannot find x", "Fatal error: out of range",
                "✘ Test run with 3 tests in 1 suite failed after 0.1 seconds", "Test Case 'A.b' failed (0.1 seconds)",
                "Executed 12 tests, with 1 failure",
            ])
            func `a line that names a failure`(line: Swift.String) {
                #expect(Rule.Application.Sweep.Failures.isFailure(line[...]))
            }

            @Test(arguments: ["Test run with 3 tests in 1 suite passed", "Executed 12 tests, with 0 failures", "Test Case 'A.b' passed", "[3/4] Compiling A"])
            func `a line that names none`(line: Swift.String) {
                #expect(!Rule.Application.Sweep.Failures.isFailure(line[...]))
            }

            @Test
            func `each failing line is kept with the three after it, and at most 200 lines of 400 characters`() {
                #expect(Rule.Application.Sweep.Failures.lines("a\nFatal error: x\n1\n2\n3\n4\nCrash\n5") == ["Fatal error: x", "1", "2", "3", "Crash", "5"])
                let long = Swift.Array(repeating: "Crash " + Swift.String(repeating: "x", count: 500), count: 300).joined(separator: "\n")
                let lines = Rule.Application.Sweep.Failures.lines(long)
                #expect(lines.count == 200)
                #expect(lines.allSatisfy { $0.count == 400 })
            }
        }
    }
#endif
