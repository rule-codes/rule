#if Command
    import Git
    import JSON
    import Path
    import Rule
    import Rule_Sweep
    import Testing
    import Version

    @testable import Rule_Fork

    @Suite struct `Rule.Fork.Oracle Tests` {
        typealias Oracle = Rule.Fork.Oracle

        let roots = ["/work/package": "", "/fork": "", "/work/upstream/Tests": "Tests"]

        @Test func `an error in a test file is a gap with its place, its quoted name and its round, and the file is set aside`() {
            let output = """
                /work/upstream/Tests/ATests/One.swift:3:8: error: no such module 'ConcurrencyExtras'
                /work/package/Tests/ATests/Two.swift:12:5: error: value of type 'Values' has no member 'uuid'
                /work/package/Tests/ATests/Two.swift:12:5: error: value of type 'Values' has no member 'uuid'
                /work/package/Tests/ATests/Two.swift:20:1: warning: unused
                error: fatalError
                """
            let round = Oracle.Round(output: output, succeeded: false, roots: roots, number: 2)
            #expect(
                round
                    == .aside(
                        gaps: [
                            .init(
                                kind: .compile,
                                file: "Tests/ATests/One.swift",
                                line: 3,
                                column: 8,
                                symbol: "ConcurrencyExtras",
                                message: "no such module 'ConcurrencyExtras'",
                                round: 2
                            ),
                            .init(
                                kind: .compile,
                                file: "Tests/ATests/Two.swift",
                                line: 12,
                                column: 5,
                                symbol: "Values",
                                message: "value of type 'Values' has no member 'uuid'",
                                round: 2
                            ),
                        ],
                        files: ["Tests/ATests/One.swift", "Tests/ATests/Two.swift"]
                    )
            )
        }

        @Test func `a module the scan for dependencies cannot find is a gap of the file that imports it`() {
            let output = "error: /work/package/Tests/ATests/Key Tests.swift:2:8 unable to resolve module dependency: 'IssueReporting'\n"
            let round = Oracle.Round(output: output, succeeded: false, roots: roots, number: 1)
            #expect(
                round
                    == .aside(
                        gaps: [
                            .init(
                                kind: .compile,
                                file: "Tests/ATests/Key Tests.swift",
                                line: 2,
                                column: 8,
                                symbol: "IssueReporting",
                                message: "unable to resolve module dependency: 'IssueReporting'",
                                round: 1
                            )
                        ],
                        files: ["Tests/ATests/Key Tests.swift"]
                    )
            )
        }

        @Test func `an error in the fork's own files stops the oracle, whatever the test files say`() {
            let output = """
                /work/package/Tests/ATests/One.swift:3:8: error: no such module 'X'
                /fork/Sources/A/A.swift:7:1: error: cannot find 'b' in scope
                """
            let round = Oracle.Round(output: output, succeeded: false, roots: roots, number: 1)
            #expect(round == .stopped("Sources/A/A.swift:7:1: error: cannot find 'b' in scope"))
        }

        @Test func `an error in a test folder beside Tests sets its file aside`() {
            let output = "/work/upstream/BoxTests/One.swift:3:8: error: no such module 'X'\n"
            let roots = ["/work/package": "", "/work/upstream/BoxTests": "BoxTests"]
            let round = Oracle.Round(output: output, succeeded: false, roots: roots, tests: ["Tests", "BoxTests"], number: 1)
            guard case .aside(_, let files) = round else {
                Issue.record("\(round)")
                return
            }
            #expect(files == ["BoxTests/One.swift"])
        }

        @Test func `a header that clang cannot find is a gap of the file that includes it`() {
            let output = "/work/package/Tests/ATests/One.m:16:9: fatal error: 'A/A.h' file not found\n"
            guard case .aside(let gaps, let files) = Oracle.Round(output: output, succeeded: false, roots: roots, number: 1) else {
                Issue.record("the build's error names no file")
                return
            }
            #expect(files == ["Tests/ATests/One.m"])
            #expect(gaps.map(\.message) == ["'A/A.h' file not found"])
        }

        @Test func `a build that fails and names no file stops the oracle with its first error`() {
            let failed = Oracle.Round(output: "error: no such package\n", succeeded: false, roots: roots, number: 1)
            #expect(failed == .stopped("error: no such package"))
            #expect(Oracle.Round(output: "Build complete!\n", succeeded: true, roots: roots, number: 1) == .compiled)
        }

        @Test func `a test target of the upstream that the fork does not declare is a gap`() {
            let gaps = Oracle.gaps(targets: ["BTests", "ATests", "CTests"], declared: ["ATests"])
            #expect(gaps.map(\.symbol) == ["BTests", "CTests"])
            #expect(gaps.allSatisfy { $0.kind == .target && $0.round == 0 })
        }

        @Test func `a failed test case of a report is a gap, once, with what its failure says`() {
            let report = """
                <testsuite name="TestResults" errors="0" tests="3" failures="2">
                <testcase classname="ATests.OneTests" name="testPasses" time="0.1"></testcase>
                <testcase classname="ATests.OneTests" name="testFails" time="0.2">
                <failure message="XCTAssertEqual failed: (&quot;1&quot;) is not equal to (&quot;2&quot;)"></failure>
                <failure message="second"></failure>
                </testcase>
                <testcase classname="ATests.Two" name="body()" time="0.2"><failure>Expectation failed: a &lt; b
                at Two.swift:4</failure></testcase>
                </testsuite>
                """
            let gaps = Oracle.gaps(failures: Rule.Sweep.XUnit.failures(in: [report]))
            #expect(
                gaps == [
                    .init(kind: .test, symbol: "ATests.OneTests.testFails", message: "XCTAssertEqual failed: (\"1\") is not equal to (\"2\")"),
                    .init(kind: .test, symbol: "ATests.Two.body()", message: "Expectation failed: a < b at Two.swift:4"),
                ]
            )
        }

        @Test func `a gap is one JSON object with the fork it was found in`() {
            let subject = Oracle.Subject(
                repository: .init(owner: "rule-forks", name: "a-b"),
                revision: Git.Object.ID(rawValue: "abc0000000000000000000000000000000000000")!,
                upstream: "https://github.com/a/b",
                matches: "1.2.3"
            )
            let gap = Oracle.Gap(kind: .compile, file: "Tests/T/F.swift", line: 3, column: 8, symbol: "X", message: "no such module 'X'", round: 1)
            let json = gap.json(of: subject)
            #expect(Swift.String(json["repository"]) == "rule-forks/a-b")
            #expect(Swift.String(json["matches"]) == "1.2.3")
            #expect(Swift.String(json["kind"]) == "compile")
            #expect(Swift.Int(json["line"]) == 3)
            #expect(Swift.Int(json["round"]) == 1)
            #expect(!json.serialize().contains("\n"))
        }
    }

    extension `Rule.Fork.Oracle Tests` {
        @Test func `the count names the upstream's test cases and the fork's own, of both reports`() {
            let xctest = """
                <testsuites><testsuite name="TestResults" tests="2">
                <testcase classname="ClocksTests.TestClockTests" name="testTimer" time="0.01"></testcase>
                <testcase classname="ClocksTests.ImmediateClockTests" name="testNow" time="0.02"></testcase>
                </testsuite></testsuites>
                """
            let testing = """
                <testsuites><testsuite name="TestResults" tests="3">
                <testcase classname="ClocksTests.UnimplementedClockTests" name="now()" time="0.01"></testcase>
                <testcase classname="Clocks_Fork_Tests.Suite" name="sleep()" time="0.01"></testcase>
                <testcase classname="Clocks_Fork_Tests.Suite" name="advance()" time="0.01"></testcase>
                </testsuite></testsuites>
                """
            let count = Oracle.Count(reports: [xctest, testing], upstream: ["ClocksTests"])
            #expect(count == .init(upstream: 3, own: 2))
        }

        @Test func `a test that fails the same way at the upstream's own tag is no gap of the fork, and is named apart`() {
            typealias Failure = Rule.Sweep.XUnit.Failure
            let record = Failure(suite: "RecordTests", name: "testRecordNever", message: "No reference was found on disk.")
            let own = Failure(suite: "SnapshotTests", name: "testImage", message: "Snapshot does not match reference.")
            let split = Oracle.gaps(failures: [record, own], failing: ["RecordTests.testRecordNever"])
            #expect(split.fork == [.init(kind: .test, symbol: "SnapshotTests.testImage", message: "Snapshot does not match reference.")])
            #expect(split.upstream == [.init(kind: .test, symbol: "RecordTests.testRecordNever", message: "No reference was found on disk.")])
            #expect(Oracle.gaps(failures: [record], failing: []).fork.count == 1)
        }

        static let comparison = #"""
            {"repository":"rule-forks/coreoffice-xmlcoder","baseline":"42f62383dbcd074440cb1f6a750b9c02df9e7325","builds":[
            {"platform":"linux","before":{"state":"red","unpassed":[{"test":"XMLCoderTests.URLBoxTests/testInvalidValues","outcome":"failed","reason":"no"},{"test":"XMLCoderTests.DateTests/testZone","outcome":"skipped"}]},"after":{"state":"red","unpassed":[{"test":"XMLCoderTests.MineTests/testMine","outcome":"failed"}]}},
            {"platform":"macos","before":{"state":"red","unpassed":[{"test":"XMLCoderTests.MacTests/testMac","outcome":"failed"}]},"after":null},
            {"platform":"windows","before":{"state":"red","unpassed":null},"after":null},
            {"platform":"embedded","before":{"state":"notrun","unpassed":[]},"after":null}]}
            """#

        @Test func `a failed test on census's list for the platform is no gap; one of the fork alone, of another platform or that the original skips stays a gap`() throws {
            let json = try JSON.parse(Self.comparison)
            let failures = ["URLBoxTests.testInvalidValues", "MacTests.testMac", "MineTests.testMine", "DateTests.testZone"].map { test in
                let parts = test.split(separator: ".").map(Swift.String.init)
                return Rule.Sweep.XUnit.Failure(suite: "XMLCoderTests.\(parts[0])", name: parts[1], message: "")
            }
            let linux = try #require(Oracle.Original(comparison: json, on: "linux"))
            let split = Oracle.gaps(failures: failures, failing: linux.failing)
            #expect(split.upstream.map(\.symbol) == ["XMLCoderTests.URLBoxTests.testInvalidValues"])
            #expect(split.fork.map(\.symbol) == ["XMLCoderTests.MacTests.testMac", "XMLCoderTests.MineTests.testMine", "XMLCoderTests.DateTests.testZone"])
            let macos = try #require(Oracle.Original(comparison: json, on: "macos"))
            #expect(Oracle.gaps(failures: failures, failing: macos.failing).upstream.map(\.symbol) == ["XMLCoderTests.MacTests.testMac"])
        }

        @Test func `a comparison with another version than the fork matches is named, one with that version or with none is not`() throws {
            #expect(Oracle.Original.other(in: try JSON.parse(#"{"version":"6.0.1"}"#), than: "6.1.0") == "6.0.1")
            #expect(Oracle.Original.other(in: try JSON.parse(#"{"version":"6.1.0"}"#), than: "6.1.0") == nil)
            #expect(Oracle.Original.other(in: try JSON.parse(#"{"version":null}"#), than: "6.1.0") == nil)
            #expect(Oracle.Original.other(in: try JSON.parse(Self.comparison), than: "6.1.0") == nil)
        }

        @Test func `a platform the original was not measured on, or without names, has no list`() throws {
            let json = try JSON.parse(Self.comparison)
            #expect(Oracle.Original(comparison: json, on: "windows") == nil)
            #expect(Oracle.Original(comparison: json, on: "embedded") == nil)
            #expect(Oracle.Original(comparison: json, on: "ios") == nil)
        }

        @Test func `a list cut short by a crash or a compiler's error is no list, and only the other says that the original compiles`() throws {
            let json = try JSON.parse(
                #"""
                {"builds":[
                {"platform":"linux","before":{"state":"red","reason":"compile","unpassed":[]}},
                {"platform":"macos","before":{"state":"red","reason":"crash","unpassed":[{"test":"BaseTests/testCompare","outcome":"failed"}]}},
                {"platform":"windows","before":{"state":"red","reason":"test","unpassed":[{"test":"BaseTests/testCompare","outcome":"failed"}]}}]}
                """#
            )
            #expect(Oracle.Original(comparison: json, on: "linux") == nil)
            #expect(Oracle.Original(comparison: json, on: "macos") == nil)
            #expect(Oracle.Original(comparison: json, on: "windows") == .init(failing: ["BaseTests.testCompare"]))
            #expect(!Oracle.Original.compiles(in: json, on: "linux"))
            #expect(Oracle.Original.compiles(in: json, on: "macos"))
            #expect(!Oracle.Original.compiles(in: json, on: "ios"))
        }

        @Test func `an original that census built without running a test has no list, so its tests run`() throws {
            let json = try JSON.parse(
                #"""
                {"builds":[
                {"platform":"macos","before":{"state":"green","reason":null,"untested":"its manifest declares no test target","unpassed":[]}},
                {"platform":"linux","before":{"state":"green","reason":null,"untested":null,"unpassed":[]}}]}
                """#
            )
            #expect(Oracle.Original(comparison: json, on: "macos") == nil)
            #expect(Oracle.Original.compiles(in: json, on: "macos"))
            #expect(Oracle.Original(comparison: json, on: "linux") == .init(failing: []))
        }

        @Test func `the original does not compile where the compiler's error is in its own sources`() {
            let output = """
                /work/upstream/.build/checkouts/a/Sources/A/A.swift:1:1: error: no such module 'B'
                /work/upstream/Source/SwiftyJSON/SwiftyJSON.swift:1215:51: error: ambiguous use of operator '<'
                """
            #expect(
                Oracle.Original.uncompiled(in: output, under: "/work/upstream")
                    == "Source/SwiftyJSON/SwiftyJSON.swift:1215:51: error: ambiguous use of operator '<'"
            )
            #expect(Oracle.Original.uncompiled(in: "error: the network is down", under: "/work/upstream") == nil)
        }
    }
#endif
