#if Command
    import File_System
    import JSON
    import Package_Manager_Model
    import Process
    import Rule
    import Rule_Composition
    import Rule_Sweep
    import Sweep
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Part {
        @Suite struct Test {
            @Test
            func `an option names one repository or several separated by spaces`() {
                #expect(Rule.Application.Sweep.Part.names(["numeric sqlite", "", "io"]) == ["numeric", "sqlite", "io"])
            }

            @Test
            func `the compile time of a tested repository's modules is a line of measures`() throws {
                let compiled = try [
                    #"{"name": "lens", "modules": [{"module": "Lens", "milliseconds": 1555}]}"#,
                    #"{"name": "prism", "modules": [{"module": "Prism", "milliseconds": 9}]}"#,
                    #"{"name": "empty", "modules": []}"#,
                ].map { try JSON.parse($0) }
                let lines = try Rule.Application.Sweep.Part.Run.measures(
                    compiled,
                    of: ["lens", "empty"],
                    at: ["lens": .init(sha: "000000000000000000000000000000000000000a", owner: "stack"), "prism": .init(sha: "b1"), "empty": .init(sha: "c1")]
                )
                #expect(
                    lines.map { $0.json.serialize() } == [
                        #"{"owner":"stack","name":"lens","sha":"000000000000000000000000000000000000000a","measures":[{"suite":"Lens","metric":"compile","value":1555}]}"#
                    ]
                )
            }

            typealias Run = Rule.Application.Sweep.Part.Run

            static let chunk = [(name: "alpha", modules: ["Alpha_Tests"]), (name: "beta", modules: ["Beta_Tests"])]
            static let listed = ["Alpha_Tests.Suite/a()", "Alpha_Tests.Suite/b()", "Beta_Tests.Suite/c()"]

            @Test
            func `a run alone that passed, failed, reached its limit or was killed has a kind of its own`() {
                let passed = Run.attempt((.exited(code: 0), "Test run with 2 tests passed after 0.1 seconds.\n"), reports: [], seconds: 1, limit: 100)
                #expect(passed.kind == .passed)
                let report = #"<testcase classname="Alpha_Tests.Suite" name="a()" time="0.1"><failure message="no"/></testcase>"#
                let failed = Run.attempt((.exited(code: 1), ""), reports: [report], seconds: 1, limit: 100)
                #expect(failed.kind == .failed)
                #expect(failed.tests == ["Alpha_Tests.Suite/a()"])
                #expect(Run.attempt((.signaled(signal: 9), ""), reports: [], seconds: 100, limit: 100).kind == .limit)
                #expect(Run.attempt((.signaled(signal: 9), ""), reports: [], seconds: 10, limit: 100).kind == .memory)
                #expect(Run.attempt((.exited(code: 1), "error: Exited with unexpected signal code 9"), reports: [], seconds: 10, limit: 100).kind == .memory)
            }

            @Test
            func `a test that failed first and passed alone is unstable, and so is one that did the reverse`() {
                let first = Sweep::Sweep.Attempt(kind: .failed, detail: "", tests: ["A/a()", "A/b()"])
                #expect(Run.unstable(first: first, passed: [:], second: .init(kind: .passed, detail: ""), passed: [:]) == ["A/a()", "A/b()"])
                let second = Sweep::Sweep.Attempt(kind: .failed, detail: "", tests: ["A/b()", "A/c()"])
                #expect(Run.unstable(first: first, passed: ["A/c()": true], second: second, passed: ["A/a()": true, "A/b()": false]) == ["A/a()", "A/c()"])
                #expect(Run.unstable(first: .init(kind: .shared, detail: ""), passed: [:], second: .init(kind: .passed, detail: ""), passed: [:]).isEmpty)
            }

            @Test
            func `a test that Linux runs through the composition is named as its own package names it, and another repository's is left out`() {
                let log = """
                    Test Case 'URLBoxTests.testInvalidValues' started at 2026-12-24 18:36:52.309
                    Test Case 'URLBoxTests.testInvalidValues' started at 2026-12-24 18:36:52.309
                    /w/fleet/coder/Tests/CoderTests/URLBoxTests.swift:64: error: URLBoxTests.testInvalidValues : XCTAssertNil failed: "a"
                    Test Case 'URLBoxTests.testInvalidValues' failed (0.002 seconds)
                    <EXPR>:0: error: URLBoxTests.testInvalidValues : threw error "URLBoxTests.testInvalidValues failed"
                    Test Case 'URLBoxTests.testInvalidValues' failed (0.002 seconds)
                    Test Case 'OtherTests.testElse' started at 2026-12-24 18:36:52.309
                    Test Case 'OtherTests.testElse' failed (0.002 seconds)
                    """
                let unpassed = Run.unpassed(
                    in: log,
                    reports: [],
                    of: ["coder__package_.URLBoxTests/testInvalidValues"],
                    forwarded: ["coder__package_.URLBoxTests": "CoderTests.URLBoxTests"]
                )
                #expect(unpassed == [.init(test: "CoderTests.URLBoxTests/testInvalidValues", outcome: .failed, reason: "XCTAssertNil failed: \"a\"")])
            }

            @Test
            func `a suite in an extension of the library's type is its repository's, in the listing, the filter and the report`() {
                let keys: Swift.Set<Swift.String> = ["Chart_Tests", "Chart.Chart.Bar.Test"]
                #expect(Run.key(listed: "Chart.Chart/Bar/Test/`a/b of a bar`()", among: keys) == "Chart.Chart.Bar.Test")
                #expect(Run.key(listed: "Chart_Tests.Suite/a()", among: keys) == "Chart_Tests")
                #expect(Run.key(of: "Chart.Chart.Bar.Test", among: keys) == "Chart.Chart.Bar.Test")
                #expect(Run.filter(["Chart_Tests", "Chart.Chart.Bar.Test"]) == #"^(Chart_Tests\.|Chart[./]Chart[./]Bar[./]Test/)"#)
                let report = #"<testsuite><testcase classname="Chart.Chart.Bar.Test" name="a()" time="1"></testcase><testcase classname="Chart_Tests.Suite" name="b()"></testcase></testsuite>"#
                let read = Rule.Sweep.XUnit(reports: [report]) { Run.key(of: Swift.String($0), among: keys) }
                #expect(read.modules["Chart.Chart.Bar.Test"]?.tests == 1)
                #expect(read.modules["Chart_Tests"]?.tests == 1)
            }

            @Test
            func `tests whose names are too long for one argument run in several filters, each test in one of them`() throws {
                var listed = (0..<900).map { "Atomics_Tests.BasicAtomicInt\($0 % 7)/testSomeOperationWithALongName\($0)" }
                listed += (0..<900).map { "Atomics_Tests.OneLargeSuite/testSomeOperationWithALongName\($0)" }
                listed += ["Atomics_Tests.free()", "Other_Tests.Suite/a()", "Other_Tests.Suite/nested/b()"]
                let keys = ["Atomics_Tests", "Other_Tests"]
                for limit in [64_000, 2_000] {
                    let filters = Run.filters(keys, listed: listed, limit: limit)
                    #expect(filters.count > 1)
                    var matched: [Swift.String: Swift.Int] = [:]
                    for filter in filters {
                        let regex = try Regex(filter)
                        let theirs = listed.filter { $0.firstMatch(of: regex) != nil }
                        #expect(theirs.reduce(0) { $0 + $1.utf8.count + 1 } <= limit)
                        for test in theirs { matched[test, default: 0] += 1 }
                    }
                    #expect(!listed.contains { matched[$0] != 1 })
                }
                #expect(Run.filters(keys, listed: Self.listed, limit: 64_000) == [Run.filter(keys)])
            }

            @Test
            func `a run that ended with 1 and names no failure says what stopped it, or that nothing was found`() {
                let log = "✔ Test run with 84 tests in 1 suite passed after 0.003 seconds.\n"
                #expect(Run.attempt((.exited(code: 1), log), reports: [], seconds: 1, limit: 100).detail == "exited(code: 1): no reason was found in its log")
                let unread = Run.attempt((.exited(code: 1), "error: Line 18: xmlParseEntityRef: no name\n" + log), reports: [], seconds: 1, limit: 100)
                #expect(unread.kind == .failed)
                #expect(unread.detail == "exited(code: 1): a report file could not be read: error: Line 18: xmlParseEntityRef: no name")
            }

            @Test
            func `a run whose test runner never started is no failing test`() {
                let log = "error: posix_spawn error: Argument list too long (7)\n"
                let attempt = Run.attempt((.exited(code: 1), log), reports: [], seconds: 1, limit: 100)
                #expect(attempt.kind == .machine)
                #expect(attempt.detail == "the test runner did not start: error: posix_spawn error: Argument list too long (7)")
                let failed = log + "✘ Test a() failed after 0.1 seconds with 1 issue.\nTest run with 1 test in 1 suite failed after 0.1 seconds.\n"
                #expect(Run.attempt((.exited(code: 1), failed), reports: [], seconds: 1, limit: 100).kind == .failed)
            }

            @Test
            func `a test target's module is taken from the manifest, also where its folder has another name`() throws {
                let member = Rule::Rule.Composition.Member(
                    name: "swiftcsv-swiftcsv",
                    checkout: File.Directory("/checkouts/swiftcsv-swiftcsv"),
                    entries: ["Package.swift", "SwiftCSV", "SwiftCSVTests"],
                    manifest: .init(
                        name: "SwiftCSV",
                        toolsVersion: .init(major: 6, minor: 4, patch: 0),
                        targets: [
                            .init(name: "SwiftCSV", kind: .regular, path: "SwiftCSV"),
                            .init(name: "SwiftCSVTests", kind: .test, dependencies: [.target(name: "SwiftCSV")], path: "Tests"),
                        ]
                    )
                )
                let written = Rule.Application.Compose.declared(tests: try Rule::Rule.Composition([member]))
                let lines = try written.split(separator: "\n").map { try JSON.parse(Swift.String($0)) }
                #expect(Run.declared(lines, among: ["SwiftCSV-SwiftCSV"]) == ["SwiftCSV-SwiftCSV": ["SwiftCSVTests"]])
            }

            @Test
            func `a failure in a shared run without a report is told of the repository that owns the test`() {
                let told = Run.told(by: "✘ Test a() failed after 0.1 seconds with 1 issue.\n", among: Self.chunk, listed: Self.listed, fleet: "/w/fleet")
                #expect(told.keys.sorted() == ["alpha"])
                #expect(told["alpha"]?.kind == .failed)
                #expect(told["alpha"]?.tests == ["Alpha_Tests.Suite/a()"])
            }

            @Test
            func `a trap while tests of two repositories ran blames neither`() {
                let log = "◇ Test a() started.\n◇ Test c() started.\nerror: Exited with unexpected signal code 4\n"
                #expect(Run.told(by: log, among: Self.chunk, listed: Self.listed, fleet: "/w/fleet").isEmpty)
                #expect(Run.told(by: log.replacing("◇ Test c() started.\n", with: ""), among: Self.chunk, listed: Self.listed, fleet: "/w/fleet").keys.sorted() == ["alpha"])
            }

            @Test
            func `a build no package failed is an outage, and one a package failed is none`() throws {
                let red = try JSON.parse(#"{"name":"alpha","state":"red","detail":"its sources do not compile"}"#)
                let network = try JSON.parse(#"{"name":"alpha","state":"notrun","detail":"the package did not resolve: error: Failed to clone repository"}"#)
                #expect(Run.outage((.exited(code: 1), ""), verdicts: [network])?.kind == .network)
                #expect(Run.outage((.exited(code: 1), ""), verdicts: [network, red]) == nil)
                #expect(Run.outage((.exited(code: 2), "cannot write: No space left on device"), verdicts: [])?.kind == .machine)
            }

            @Test
            func `a later round killed for memory is an outage, after an earlier round failed a package`() throws {
                let red = try JSON.parse(#"{"name":"alpha","state":"red","detail":"its sources do not compile"}"#)
                let killed = try JSON.parse(#"{"name":"beta","state":"notrun","detail":"the build was killed (round 2); it may have run out of memory"}"#)
                #expect(Run.outage((.exited(code: 1), ""), verdicts: [red, killed])?.kind == .machine)
            }

            @Test
            func `a build killed for memory runs again with two compilers, then with one, and another outage changes nothing`() {
                let memory = Sweep::Sweep.Attempt(kind: .machine, detail: "the build was killed (round 1); it may have run out of memory")
                let network = Sweep::Sweep.Attempt(kind: .network, detail: "error: Failed to clone repository")
                #expect(Run.jobs(after: []) == nil)
                #expect(Run.jobs(after: [network]) == nil)
                #expect(Run.jobs(after: [memory]) == 2)
                #expect(Run.jobs(after: [memory, network]) == 2)
                #expect(Run.jobs(after: [memory, memory]) == 1)
            }

            @Test
            func `a module's XCTest results stand beside its Swift Testing ones, and alone not where those are not whole`() {
                let listed = ["Lens_Tests.LensTests/testA", "Lens_Tests.Suite/`opens`()"]
                let log = """
                    Test Case '-[Lens_Tests.LensTests testA]' started.
                    Test Case '-[Lens_Tests.LensTests testA]' passed (0.001 seconds).
                    """
                let events = [
                    #"{"kind":"test","payload":{"id":"Lens_Tests.Suite/`opens`()/T.swift:3:4","kind":"function","name":"`opens`()"},"version":0}"#,
                    #"{"kind":"event","payload":{"instant":{"absolute":1},"kind":"testStarted","testID":"Lens_Tests.Suite/`opens`()/T.swift:3:4"},"version":0}"#,
                    #"{"kind":"event","payload":{"instant":{"absolute":2},"kind":"runEnded","messages":[]},"version":0}"#,
                ].joined(separator: "\n")
                let both = Rule::Rule.Sweep.XUnit(reports: Run.reports(events: events, log: log, listed: listed))
                #expect(both.modules["Lens_Tests"]?.tests == 2)
                #expect(Run.reports(events: "", log: log, listed: listed).isEmpty)
                #expect(Run.reports(events: "", log: log, listed: [listed[0]]).count == 1)
            }

            @Test
            func `the sweep finds the runner of a repository with a dot in its name as the composition names it`() {
                #expect(Run.suite(of: "groue-GRDB.swift") == "groue-grdb-swift (package)")
                #expect(Run.suite(of: "lens") == "lens (package)")
            }

            @Test
            func `a compiler crash is built once more, and only the first of a repository`() {
                var build = Rule.Application.Compose.Build()
                let crash = Rule::Rule.Composition.Failure(member: .init(_unchecked: "alpha"), inTests: false, message: "the compiler crashed on alpha/a.swift: x")
                let error = Rule::Rule.Composition.Failure(member: .init(_unchecked: "beta"), inTests: false, message: "beta/b.swift:1:1: error: x")
                let again = [[error], [crash, error], [crash]].map { build.crashed(first: $0) }
                #expect(again == [false, true, false])
                #expect(build.crashes.keys.sorted() == ["alpha"])
            }

            @Test
            func `what compose says of a member is of the repository, whatever the case of its name`() throws {
                let names = ["lens", "SwiftyJSON-SwiftyJSON"]
                #expect(Rule.Application.Sweep.Part.Run.repository(of: "swiftyjson-swiftyjson", among: names) == "SwiftyJSON-SwiftyJSON")
                #expect(Rule.Application.Sweep.Part.Run.repository(of: "lens", among: names) == "lens")
                #expect(Rule.Application.Sweep.Part.Run.repository(of: "prism", among: names) == "prism")
                let lines = try Rule.Application.Sweep.Part.Run.measures(
                    [try JSON.parse(#"{"name": "lens-lens", "modules": [{"module": "Lens", "milliseconds": 7}]}"#)],
                    of: ["Lens-Lens"],
                    at: ["Lens-Lens": .init(sha: "000000000000000000000000000000000000000a", owner: "stack")]
                )
                #expect(
                    lines.map { $0.json.serialize() } == [
                        #"{"owner":"stack","name":"Lens-Lens","sha":"000000000000000000000000000000000000000a","measures":[{"suite":"Lens","metric":"compile","value":7}]}"#
                    ]
                )
            }
        }
    }
#endif
