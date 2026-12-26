#if Command
    import Rule
    import Testing

    @testable import Rule_Composition

    @Suite struct `Rule.Composition.Log.unmeasured Tests` {
        typealias Log = Rule.Composition.Log

        static let spread =
            "/w/fleet/json/Tests/SwiftyJSONTests/PerformanceTests.swift:127: error: PerformanceTests.testLargeDictionaryMethodPerformance : failed: "
            + "The relative standard deviation of the measurements is 23.034% which is higher than the max allowed of 10.000%."
        static let expectation =
            "/w/fleet/json/Tests/SwiftyJSONTests/PerformanceTests.swift:120: error: PerformanceTests.testLargeDictionaryMethodPerformance : "
            + "XCTAssertEqual failed: (\"1\") is not equal to (\"2\")"
        static let quoting =
            "/w/fleet/json/Tests/SwiftyJSONTests/PerformanceTests.swift:120: error: PerformanceTests.testLargeDictionaryMethodPerformance : "
            + "XCTAssertEqual failed: (\"The relative standard deviation of the measurements is high\") is not equal to (\"\")"

        static func run(_ errors: [Swift.String], failures: Swift.Int) -> Swift.String {
            ([
                "Test Suite 'All tests' started at 2026-12-24 18:36:52.309",
                "Test Case 'PerformanceTests.testLargeDictionaryMethodPerformance' started at 2026-12-24 18:36:52.309",
            ] + errors + [
                "Test Case 'PerformanceTests.testLargeDictionaryMethodPerformance' failed (1.3 seconds)",
                "Test Suite 'All tests' failed at 2026-12-24 18:37:05.000",
                "\t Executed 146 tests, with \(failures) failure\(failures == 1 ? "" : "s") (0 unexpected) in 13.68 (13.68) seconds",
            ]).joined(separator: "\n")
        }

        @Test func `skipped tests are no failures`() {
            let log = "\t Executed 1883 tests, with 23 tests skipped and 0 failures (0 unexpected) in 13.68 (13.68) seconds"
            #expect(!Log.failed(in: log))
            #expect(Log.failed(in: log.replacing("0 failures", with: "1 failure")))
            #expect(Log.failed(in: log.replacing("0 failures", with: "12 failures")))
        }

        @Test func `a run whose only failure is the spread of a measure block passes and names the test`() {
            let log = Self.run([Self.spread], failures: 1)
            #expect(Log.unmeasured(in: log) == ["PerformanceTests.testLargeDictionaryMethodPerformance"])
            #expect(!Log.failed(in: log))
            #expect(Log.passed(exit: 1, log))
            #expect(Log.note("its tests pass", log) == "its tests pass; could not be measured: PerformanceTests.testLargeDictionaryMethodPerformance")
        }

        @Test func `the spread beside a failed expectation of the same test stays a failure`() {
            let log = Self.run([Self.expectation, Self.spread], failures: 2)
            #expect(Log.unmeasured(in: log).isEmpty)
            #expect(Log.failed(in: log))
            #expect(!Log.passed(exit: 1, log))
        }

        @Test func `the spread beside a failed expectation of another test stays a failure`() {
            let other = Self.expectation.replacing("testLargeDictionaryMethodPerformance", with: "testOther")
            let log = Self.run([Self.spread, "Test Case 'PerformanceTests.testOther' started at 0", other, "Test Case 'PerformanceTests.testOther' failed (0.0 seconds)"], failures: 2)
            #expect(Log.failed(in: log))
            #expect(!Log.passed(exit: 1, log))
        }

        @Test func `a failed expectation alone stays a failure`() {
            let log = Self.run([Self.expectation], failures: 1)
            #expect(Log.unmeasured(in: log).isEmpty)
            #expect(Log.failed(in: log))
            #expect(!Log.passed(exit: 1, log))
        }

        @Test func `another text that holds the same words stays a failure`() {
            let log = Self.run([Self.quoting], failures: 1)
            #expect(Log.unmeasured(in: log).isEmpty)
            #expect(Log.failed(in: log))
        }

        @Test func `a run that crashed after the spread does not pass`() {
            let log = Self.run([Self.spread], failures: 1) + "\nerror: Exited with unexpected signal code 4"
            #expect(!Log.passed(exit: 1, log))
        }
    }
#endif
