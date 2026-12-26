#if Command
    import Rule
    import Rule_Fork
    import Testing

    @Suite struct `Rule.Fork.Oracle.Hang Tests` {
        @Test
        func `a test that started and did not end is named from the events, without its file`() {
            let events = [
                Self.event("testStarted", "M.S"),
                Self.event("testStarted", "M.S/done()/A.swift:1:2"),
                Self.event("testStarted", "M.S/`a hang`()/A.swift:3:4"),
                Self.event("testEnded", "M.S/done()/A.swift:1:2"),
                Self.event("testStarted", "M.free()/A.swift:5:6"),
                Self.event("testSkipped", "M.free()/A.swift:5:6"),
                "{\"kind\":\"test\",\"payload\":{}}",
                "not a record",
            ].joined(separator: "\n")
            #expect(Rule.Fork.Oracle.Hang.unended(in: events) == ["M.S/`a hang`()"])
        }

        @Test
        func `an XCTest test is named from the command of the process that still runs it`() {
            let running = """
                /a/b.build/M-test-runner M.X/testStuck
                /Applications/Xcode.app/usr/bin/xctest -XCTest M.Y/testOther /a/M.xctest
                /usr/bin/env sleep 100
                """
            #expect(Rule.Fork.Oracle.Hang.xctest(in: running) == ["M.X/testStuck", "M.Y/testOther"])
        }

        @Test
        func `where no test is named, the last lines of the log are`() {
            let hang = Rule.Fork.Oracle.Hang(limit: "no output for 600 s", events: "", running: "", log: "one\ntwo")
            #expect(hang.message.contains("no output for 600 s"))
            #expect(hang.message.hasSuffix("one | two"))
        }

        @Test
        func `where the events name nothing, the tests come from the log, and a started one asks for a serial run`() {
            let log = """
                ◇ Test run started.
                ◇ Suite S started.
                ◇ Test done() started.
                ◇ Test stuck() started.
                ◇ Test "a b" started.
                ◇ Test case passing 1 argument value → 1 to many(_:) started.
                ◇ Test many(_:) started.
                ✘ Test stuck() recorded an issue at A.swift:1: it failed after all
                ✔ Test done() passed after 0.001 seconds.
                ✘ Test many(_:) with 2 test cases failed after 0.001 seconds.
                Test Case '-[M.X testStuck]' started.
                """
            let hang = Rule.Fork.Oracle.Hang(limit: "no output for 600 s", events: "", running: "", log: log)
            #expect(hang.tests == ["stuck()", "\"a b\""])
            #expect(hang.half == hang.tests)
            let ended = Rule.Fork.Oracle.Hang(limit: "l", events: "", running: "", log: "◇ Test a() started.\n✔ Test a() passed after 1 seconds.")
            #expect(ended.tests.isEmpty)
            #expect(ended.half == [])
            #expect(Rule.Fork.Oracle.Hang(limit: "l", events: "", running: "/a/b M.X/testStuck", log: log).half == nil)
        }

        static func event(_ kind: Swift.String, _ test: Swift.String) -> Swift.String {
            "{\"kind\":\"event\",\"payload\":{\"kind\":\"\(kind)\",\"testID\":\"\(test)\"},\"version\":0}"
        }
    }
#endif
