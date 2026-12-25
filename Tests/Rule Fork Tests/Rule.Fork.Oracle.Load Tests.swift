#if Command
    import Rule
    import Rule_Fork
    import Rule_Sweep
    import Testing

    @Suite struct `Rule.Fork.Oracle.Load Tests` {
        typealias Oracle = Rule.Fork.Oracle

        static func report(failing: Swift.Set<Swift.String> = [], without lost: Swift.Set<Swift.String> = []) -> [Swift.String] {
            let cases = ["testA", "testB"].filter { !lost.contains($0) }.map { name in
                "<testcase classname=\"M.T\" name=\"\(name)\">\(failing.contains(name) ? "<failure message=\"failure\"></failure>" : "")</testcase>"
            }
            return ["<testsuites>\(cases.joined())</testsuites>"]
        }

        let tests = Oracle.Listing(tests: ["M.T/testA", "M.T/testB"])

        @Test func `a test that fails in one run is taken out, and the others run on, up to three times`() {
            var load = Oracle.Load(tests)
            load.take(reports: Self.report())
            load.take(reports: Self.report(failing: ["testA"]))
            #expect(load.failed.tests == ["M.T/testA"])
            #expect(load.failures == [.init(suite: "M.T", name: "testA", message: "failure")])
            #expect(!load.isOver)
            load.take(reports: Self.report(failing: ["testA"]))
            #expect(load.isOver)
            #expect(load.failed.tests == ["M.T/testA"])
            #expect(load.pending.tests == ["M.T/testB"])
            #expect(load.results(of: "M.T/testA") == 2)
            #expect(load.results(of: "M.T/testB") == 3)
        }

        @Test func `no run is needed without a test, nor once every test failed`() {
            #expect(Oracle.Load(.init(tests: [])).isOver)
            var load = Oracle.Load(tests)
            load.take(reports: Self.report(failing: ["testA", "testB"]))
            #expect(load.isOver)
            #expect(load.runs == 1)
        }

        @Test func `a run that lost a test says nothing of the original, and is a failure of the fork`() {
            var original = Oracle.Load(tests)
            original.take(reports: Self.report(without: ["testB"]))
            #expect(original.failed.tests.isEmpty)
            #expect(original.results(of: "M.T/testB") == 0)
            var fork = Oracle.Load(tests)
            fork.take(reports: Self.report(without: ["testB"]), isLossFailure: true)
            #expect(fork.failed.tests == ["M.T/testB"])
            #expect(fork.failures == [.init(suite: "M.T", name: "testB", message: "it gave no result in a run of the whole suite")])
        }

        @Test func `a failure for the spread of its times alone is none under load`() {
            var load = Oracle.Load(tests)
            load.take(reports: Self.report(failing: ["testA"]), spread: ["T.testA"])
            #expect(load.failed.tests.isEmpty)
            #expect(load.results(of: "M.T/testA") == 1)
        }

        @Test func `the error lines of a failed test are its own, on Linux and on macOS, and its message is the first`() {
            let failure = Rule.Sweep.XUnit.Failure(suite: "M.T", name: "testA", message: "failure")
            let linux = "/a/T.swift:4: error: T.testA : XCTAssertTrue failed\n/a/T.swift:9: error: T.testB : XCTAssertNil failed\n"
            #expect(Oracle.errors(of: failure, in: [linux, linux]) == ["/a/T.swift:4: error: T.testA : XCTAssertTrue failed"])
            #expect(Oracle.explained(failure, in: [linux]).message == "XCTAssertTrue failed")
            let macos = "/a/T.swift:4: error: -[M.T testA] : XCTAssertTrue failed\n"
            #expect(Oracle.explained(failure, in: [macos]).message == "XCTAssertTrue failed")
            #expect(Oracle.errors(of: failure, in: [""]) == ["failure"])
            #expect(Oracle.explained(failure, in: [""]) == failure)
        }
    }
#endif
