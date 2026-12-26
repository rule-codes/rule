#if Command
    import Rule
    import Rule_Fork
    import Rule_Sweep
    import Testing

    @Suite struct `Rule.Fork.Oracle.Listing Tests` {
        typealias Oracle = Rule.Fork.Oracle

        let output = """
            $ swift test list --skip-build
            [1/1] Planning build
            warning: 'a': see a.b (c)
            /a/Package.swift:3:1: warning: unused (c)
            (extension in Kit):Kit.Box/Inside/inBox()
            Kit.Box/Inside/inBox()
            ATests.Old/testA
            ATests.New/ends()
            ATests.New/`Inner one`/`a / b (c)`()
            ATests.free()
            ATests.free()
            BTests.NewB/b()
            """

        let report = """
            <testsuites><testsuite name="TestResults" errors="0" tests="3" failures="0" skipped="1">
            <testcase classname="ATests.Old" name="testA" time="0.1"></testcase>
            <testcase classname="(extension in Kit):Kit.Box.Inside" name="inBox()" time="0.1"/>
            <testcase classname="Kit.Box.Inside" name="inBox()" time="0.1"/>
            <testcase classname="ATests" name="free()" time="0.1"/>
            <testcase classname="BTests.NewB" name="b()"><skipped/></testcase>
            </testsuite></testsuites>
            """

        @Test func `the listing keeps each test once, one in an extension of the library too, and no other line of the output`() {
            let listing = Oracle.Listing(output: output)
            #expect(
                listing.tests == [
                    "(extension in Kit):Kit.Box/Inside/inBox()", "Kit.Box/Inside/inBox()",
                    "ATests.Old/testA", "ATests.New/ends()", "ATests.New/`Inner one`/`a / b (c)`()", "ATests.free()", "BTests.NewB/b()",
                ]
            )
        }

        @Test func `a test that ends its process leaves it and the tests beside it without a result, and a skipped test has one`() {
            let listing = Oracle.Listing(output: output)
            let missing = listing.missing(in: [report])
            #expect(missing.tests == ["ATests.New/ends()", "ATests.New/`Inner one`/`a / b (c)`()"])
            #expect(missing.halves.map(\.tests) == [["ATests.New/ends()"], ["ATests.New/`Inner one`/`a / b (c)`()"]])
            #expect(Oracle.Listing(tests: []).halves.isEmpty)
        }

        @Test func `a test runs apart by a filter that its whole name fits`() {
            let listing = Oracle.Listing(tests: ["ATests.New/ends()", "ATests.Old/testA"])
            #expect(listing.filters == ["--filter", #"^ATests\.New/ends\(\)(/|$)"#, "--filter", #"^ATests\.Old/testA(/|$)"#])
        }

        @Test func `the test that ends its process counts as one that ran and failed`() {
            let listing = Oracle.Listing(output: output)
            let ended = Oracle.Listing(tests: ["ATests.New/ends()"]).failures(message: "trap")
            #expect(ended == [.init(suite: "ATests.New", name: "ends()", message: "trap")])
            #expect(Oracle.gaps(failures: ended) == [.init(kind: .test, symbol: "ATests.New.ends()", message: "trap")])
            let count = Oracle.Count(reports: [report], ended: ended, upstream: ["ATests"])
            #expect(count.upstream == 3)
            #expect(count.own == 3)
            #expect(listing.tally(of: ["ATests"], reports: [report], ended: ended, failures: ended, alone: .init(tests: [])) == "4 listed, 3 ran, 2 passed, 1 failed, 0 skipped, 0 not measured")
            #expect(listing.tally(of: ["BTests"], reports: [report], ended: ended, failures: ended, alone: .init(tests: [])) == "1 listed, 1 ran, 0 passed, 0 failed, 1 skipped, 0 not measured")
        }

        @Test func `a test in Objective-C has no module in its name, and is listed and counted by its class`() {
            let listing = Oracle.Listing(output: "ATests.Old/testA\nVALBoxTests/test_box\nSources/Kit\n/a/testB\nBuilding for debugging...")
            #expect(listing.tests == ["ATests.Old/testA", "VALBoxTests/test_box"])
            let classes = Oracle.Listing.classes(inObjectiveC: "@interface VALBoxTests : XCTestCase\n@end\n\n@implementation VALBoxTests\n@end\n@implementation NSString(Box)")
            #expect(classes == ["VALBoxTests", "NSString"])
            let report = """
                <testcase classname="ATests.Old" name="testA"/><testcase classname="VALBoxTests" name="test_box"/>\
                <testcase classname="ForkTests.Own" name="testC"/>
                """
            #expect(listing.missing(in: [report]).tests.isEmpty)
            let count = Oracle.Count(reports: [report], upstream: ["ATests"] + classes)
            #expect(count.upstream == 2)
            #expect(count.own == 1)
            let tally = listing.tally(of: ["ATests"] + classes, reports: [report], ended: [], failures: [], alone: .init(tests: []))
            #expect(tally == "2 listed, 2 ran, 2 passed, 0 failed, 0 skipped, 0 not measured")
        }

        @Test func `a failure that is left out, for the spread of its times alone, is not measured and is no pass`() {
            let report = "<testcase classname=\"ATests.Old\" name=\"testA\"><failure message=\"failure\"></failure></testcase>"
            let tally = Oracle.Listing(tests: ["ATests.Old/testA"]).tally(of: ["ATests"], reports: [report], ended: [], failures: [], alone: .init(tests: []))
            #expect(tally == "1 listed, 1 ran, 0 passed, 0 failed, 0 skipped, 1 not measured")
        }

        @Test func `a test that fails beside the others and passes alone is no failure and counts as passed`() {
            let listing = Oracle.Listing(tests: ["ATests.New/ends()", "ATests.Old/testA", "ATests.Old/testB", "ATests.Old/testC"])
            let failure = "><failure message=\"no such file\"></failure></testcase>"
            let shared = """
                <testcase classname="ATests.New" name="ends()"/><testcase classname="ATests.Old" name="testA"\(failure)\
                <testcase classname="ATests.Old" name="testB"\(failure)<testcase classname="ATests.Old" name="testC"/>
                """
            let failures = Rule.Sweep.XUnit.failures(in: [shared])
            #expect(listing.failed(failures).tests == ["ATests.Old/testA", "ATests.Old/testB"])
            let first = Oracle.Listing(tests: ["ATests.Old/testA"]).passed(in: ["<testcase classname=\"ATests.Old\" name=\"testA\"/>"])
            let second = Oracle.Listing(tests: ["ATests.Old/testB"]).passed(in: ["<testcase classname=\"ATests.Old\" name=\"testB\"\(failure)"])
            #expect(first.tests == ["ATests.Old/testA"])
            #expect(second.tests.isEmpty)
            #expect(Oracle.Listing(tests: ["ATests.Old/testA"]).passed(in: []).tests.isEmpty)
            let left = first.unfailed(failures)
            #expect(left.map(\.name) == ["testB"])
            #expect(
                listing.tally(of: ["ATests"], reports: [shared], ended: [], failures: left, alone: first)
                    == "4 listed, 4 ran, 3 passed, 1 failed, 0 skipped, 0 not measured"
            )
        }

        @Test(arguments: [
            ("ATests.free()", "ATests", "free()"),
            ("ATests.New/`Inner one`/`a / b (c)`()", "ATests.New.`Inner one`", "`a / b (c)`()"),
        ])
        func `a listed test splits into its suite and its name as the report writes them`(test: Swift.String, suite: Swift.String, name: Swift.String) {
            let failure = Oracle.Listing(tests: [test]).failures(message: "trap")
            #expect(failure == [.init(suite: suite, name: name, message: "trap")])
        }
    }
#endif
