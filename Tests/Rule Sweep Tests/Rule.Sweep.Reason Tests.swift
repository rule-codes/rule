#if Command
    import JSON
    import Rule
    import Sweep
    import Testing

    @testable import Rule_Sweep

    @Suite struct `Rule.Sweep.Reason Tests` {
        @Test func `a compile error is named with its file and line`() throws {
            let log = """
                + swift build --enable-all-traits --scratch-path C:/b
                Building for debugging...
                [12/40] Compiling Kernel Bits.swift
                C:\\w\\fleet\\kernel\\Sources\\Kernel\\Bits.swift:41:17: error: cannot convert value of type 'Int' to expected argument type 'UInt8'
                     39 |     func narrow(_ value: Int) -> UInt8 {
                     40 |         let bits = value
                     41 |         return bits
                        |                 `- error: cannot convert value of type 'Int' to expected argument type 'UInt8'
                C:\\w\\fleet\\kernel\\Sources\\Kernel\\Bits.swift:52:9: error: cannot find 'width' in scope
                error: fatalError
                """
            let reason = Rule.Sweep.Reason(log: log)
            #expect(reason.error == "fleet/kernel\\Sources\\Kernel\\Bits.swift:41:17: error: cannot convert value of type 'Int' to expected argument type 'UInt8'")
            #expect(reason.failed.isEmpty)
            #expect(reason.trap == nil)
            let text = try #require(reason.text)
            #expect(text.hasPrefix("error: fleet/kernel\\Sources\\Kernel\\Bits.swift:41:17: error: cannot convert"))
            #expect(text.contains("41 |         return bits"))
            #expect(!text.contains("cannot find 'width'"))
            #expect(text.count <= Rule.Sweep.Reason.limit)
        }

        @Test func `a compile error a test prints as text is not taken for the package's own`() throws {
            let log = """
                ✘ Test `a refused connection is unmeasured`() recorded an issue at Inventory Tests.swift:62:13: Expectation failed: text.hasPrefix("UNMEASURED")
                red b fleet/b/Sources/B/b.swift:3:39: error: cannot find 'extra' in scope
                ✘ Test run with 2 tests in 1 suite failed after 0.003 seconds with 1 issue.
                """
            let reason = Rule.Sweep.Reason(log: log)
            #expect(reason.error == nil)
            #expect(reason.failed == ["`a refused connection is unmeasured`()"])
            #expect(Rule.Sweep.Reason.compiler("/w/work/fleet/json/Tests/JSON Macros Tests/JSON Macros Tests.swift:21:66: error: no"))
            #expect(!Rule.Sweep.Reason.compiler("red b fleet/b/Sources/B/b.swift:3:39: error: cannot find 'extra' in scope"))
        }

        @Test func `two failed Swift Testing tests are named`() throws {
            let log = """
                + swift test --enable-all-traits --scratch-path C:/b
                Build complete! (80.12s)
                ◇ Test run started.
                ◇ Suite `Parser Tests` started.
                ◇ Test `an empty input parses`() started.
                ◇ Test `a number parses`() started.
                ◇ Test `a string parses`() started.
                ✔ Test `an empty input parses`() passed after 0.001 seconds.
                ✘ Test `a number parses`() recorded an issue at Parser Tests.swift:18:9: Expectation failed: (value → 12) == 13
                ✘ Test `a number parses`() failed after 0.002 seconds with 1 issue.
                ✘ Test `a string parses`() recorded an issue at Parser Tests.swift:25:9: Expectation failed: (text → "a") == "b"
                ✘ Test `a string parses`() failed after 0.002 seconds with 1 issue.
                ✘ Suite `Parser Tests` failed after 0.003 seconds with 2 issues.
                ✘ Test run with 3 tests in 1 suite failed after 0.003 seconds with 2 issues.
                """
            let reason = Rule.Sweep.Reason(log: log)
            #expect(reason.error == nil)
            #expect(reason.failed == ["`a number parses`()", "`a string parses`()"])
            #expect(reason.failures == 2)
            #expect(reason.trap == nil)
            let text = try #require(reason.text)
            #expect(text.hasPrefix("failed (2): `a number parses`(), `a string parses`()"))
            #expect(text.contains("Parser Tests.swift:18:9: Expectation failed: (value → 12) == 13"))
            #expect(text.contains("Parser Tests.swift:25:9: Expectation failed"))
        }

        @Test func `a trap names the test that was running and its message, ahead of a long tail`() throws {
            let tail = (1...60).map { "[\($0)/60] Linking an unrelated product \($0)" }.joined(separator: "\n")
            let log = """
                + swift test --enable-all-traits --scratch-path C:/b
                ◇ Test run started.
                ◇ Test `bits round`() started.
                ✔ Test `bits round`() passed after 0.001 seconds.
                ◇ Test `a wide value narrows`() started.
                Swift/Integers.swift:3729: Fatal error: Not enough bits to represent the passed value
                Current stack trace:
                0    libswiftCore.dll  _assertionFailure
                error: Exited with unexpected signal code 3
                \(tail)
                """
            let reason = Rule.Sweep.Reason(log: log)
            #expect(reason.running == ["`a wide value narrows`()"])
            #expect(reason.trap == "Swift/Integers.swift:3729: Fatal error: Not enough bits to represent the passed value")
            #expect(reason.failed.isEmpty)
            let text = try #require(reason.text)
            #expect(text.hasPrefix("trapped while `a wide value narrows`() ran: Swift/Integers.swift:3729: Fatal error: Not enough bits to represent the passed value"))
            #expect(text.contains("◇ Test `a wide value narrows`() started."))
            #expect(!text.contains("Linking an unrelated product 60"))
            #expect(text.count <= Rule.Sweep.Reason.limit)
        }

        @Test func `a log with no error, failure or trap gives no reason`() {
            #expect(Rule.Sweep.Reason(log: "Build complete!\n✔ Test run with 2 tests passed after 0.1 seconds.").text == nil)
        }

        @Test func `more than ten failed tests are counted and the reason stays within its limit`() throws {
            let log = (1...30).map { "✘ Test `case \($0)`() failed after 0.001 seconds with 1 issue." }.joined(separator: "\n")
            let reason = Rule.Sweep.Reason(log: log)
            #expect(reason.failed.count == Rule.Sweep.Reason.most)
            #expect(reason.failures == 30)
            let text = try #require(reason.text)
            #expect(text.contains(" and 20 more"))
            #expect(text.count <= Rule.Sweep.Reason.limit)
        }
    }

    extension `Rule.Sweep.Reason Tests` {
        @Test func `every failed test keeps its issue line in full, past the limit of the excerpt`() throws {
            let message = Swift.String(repeating: "x", count: 700)
            let issues = (1...12).map { "✘ Test `case \($0)`() recorded an issue at Parser Tests.swift:\($0):9: Expectation failed: \(message) \($0)" }
            let log = issues.joined(separator: "\n")
            let reason = Rule.Sweep.Reason(log: log)
            #expect(reason.issues == issues)
            let text = try #require(reason.text)
            for issue in issues { #expect(text.contains(issue)) }
        }

        @Test func `XCTest issue lines are kept`() throws {
            let log = """
                Test Case 'Parser.testNumber' started at 2026-12-22 07:00:00.000
                /w/work/fleet/parser/Tests/Parser Tests/Parser.swift:12: error: Parser.testNumber : XCTAssertEqual failed: ("12") is not equal to ("13")
                Test Case 'Parser.testNumber' failed (0.001 seconds)
                """
            let reason = Rule.Sweep.Reason(log: log)
            #expect(reason.issues == [#"fleet/parser/Tests/Parser Tests/Parser.swift:12: error: Parser.testNumber : XCTAssertEqual failed: ("12") is not equal to ("13")"#])
        }

        @Test func `a log with Windows line ends is read line by line`() throws {
            let log = [
                "◇ Test run started.",
                "✘ Test `a number parses`() recorded an issue at Parser Tests.swift:18:9: Expectation failed: false",
                "✘ Test `a number parses`() failed after 0.002 seconds with 1 issue.",
                "C:\\w\\fleet\\clock\\Sources\\Clock.swift:33:25: error: expression uses unsafe constructs",
            ].joined(separator: "\r\n")
            let reason = Rule.Sweep.Reason(log: log)
            #expect(reason.failed == ["`a number parses`()"])
            #expect(reason.issues.count == 1)
            #expect(reason.error == "fleet/clock\\Sources\\Clock.swift:33:25: error: expression uses unsafe constructs")
        }

        @Test func `a red result takes the reason as its detail, and other results stay as they are`() {
            let log = "Sources/A/A.swift:3:5: error: cannot find 'b' in scope"
            let red = Sweep::Sweep.Result(name: "a", owner: "stack", state: .red, detail: "build exited with status 1", part: "g1")
            var given = red
            given.detail = "error: Sources/A/A.swift:3:5: error: cannot find 'b' in scope\nlog:\nSources/A/A.swift:3:5: error: cannot find 'b' in scope"
            #expect(Rule.Sweep.Reason.result(red, log: log) == given)
            var hung = red
            hung.detail = "test hung: no output for 900 s; its last line: x"
            #expect(Rule.Sweep.Reason.result(hung, log: log) == hung)
            let green = Sweep::Sweep.Result(name: "a", owner: "stack", state: .green, detail: "", part: "g1")
            #expect(Rule.Sweep.Reason.result(green, log: log) == green)
        }
    }
#endif
