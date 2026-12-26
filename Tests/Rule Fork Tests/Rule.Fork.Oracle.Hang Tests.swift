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

        static func event(_ kind: Swift.String, _ test: Swift.String) -> Swift.String {
            "{\"kind\":\"event\",\"payload\":{\"kind\":\"\(kind)\",\"testID\":\"\(test)\"},\"version\":0}"
        }
    }
#endif
