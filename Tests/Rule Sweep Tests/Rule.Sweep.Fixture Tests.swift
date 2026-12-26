#if Command
    import JSON
    import Rule
    import Testing

    @testable import Rule_Sweep

    @Suite struct `Rule.Sweep.Fixture Tests` {
        func results(_ text: Swift.String) throws -> [JSON] {
            try JSON.parse(text).array ?? []
        }

        @Test func `each check has the package that fails as its check can`() {
            #expect(Rule.Sweep.Fixture(check: "linux-release") == .tests)
            #expect(Rule.Sweep.Fixture(check: "windows") == .tests)
            #expect(Rule.Sweep.Fixture(check: "embedded") == .build)
            #expect(Rule.Sweep.Fixture(check: "allocations") == .allocations)
            #expect(Rule.Sweep.Fixture(check: "validate") == .allocations)
            #expect(Rule.Sweep.Fixture(check: "coverage") == .reports)
            #expect(Rule.Sweep.Fixture(check: "hidden") == .hidden)
            #expect(Rule.Sweep.Fixture(check: "hops") == .hidden)
        }

        @Test func `a red for the stated reason is a failure, a green or another red is not`() throws {
            let fixture = Rule.Sweep.Fixture.tests
            #expect(fixture.judge(check: "linux", results: try results(#"[{"name":"must-fail","state":"red","detail":"a test fails: the package that must fail"}]"#), logs: "").failed)
            #expect(fixture.judge(check: "linux", results: try results(#"[{"name":"must-fail","state":"red","detail":"a test fails"}]"#), logs: "✘ the package that must fail").failed)
            #expect(!fixture.judge(check: "linux", results: try results(#"[{"name":"must-fail","state":"red","detail":"no such module"}]"#), logs: "").failed)
            #expect(!fixture.judge(check: "linux", results: try results(#"[{"name":"must-fail","state":"green","detail":"its tests pass"}]"#), logs: "the package that must fail").failed)
            #expect(!fixture.judge(check: "linux", results: [], logs: "the package that must fail").failed)
        }

        @Test func `an allocation count fails as stated only with a call over its limit`() throws {
            let fixture = Rule.Sweep.Fixture.allocations
            #expect(fixture.judge(check: "allocations", results: try results(#"[{"name":"must-fail","state":"red","over":1,"detail":""}]"#), logs: "").failed)
            #expect(!fixture.judge(check: "allocations", results: try results(#"[{"name":"must-fail","state":"red","detail":"did not build"}]"#), logs: "").failed)
            #expect(!fixture.judge(check: "allocations", results: try results(#"[{"name":"must-fail","state":"green","over":0,"detail":""}]"#), logs: "").failed)
        }

        @Test func `a sweep with no green and no red measured only when nothing planned was left`() throws {
            #expect(Rule.Sweep.Fixture.measured(results: try results(#"[{"state":"notrun"},{"state":"red"}]"#), planned: true))
            #expect(!Rule.Sweep.Fixture.measured(results: try results(#"[{"state":"notrun"},{"state":"excepted"}]"#), planned: true))
            #expect(!Rule.Sweep.Fixture.measured(results: [], planned: true))
            #expect(Rule.Sweep.Fixture.measured(results: try results(#"[{"state":"offplatform"}]"#), planned: true))
            #expect(Rule.Sweep.Fixture.measured(results: [], planned: false))
        }

        @Test func `a package no runner can read is no failure of the check`() throws {
            let unread = #"{"state":"notrun","detail":"its resolve needs a repository this runner cannot read"}"#
            let needs = #"{"state":"notrun","detail":"it depends on a package that needs a repository this runner cannot read"}"#
            #expect(Rule.Sweep.Fixture.measured(results: try results("[\(unread),\(needs)]"), planned: true))
            #expect(!Rule.Sweep.Fixture.measured(results: try results(#"[\#(unread),{"state":"notrun","detail":"the build did not end"}]"#), planned: true))
        }

        @Test func `each check's package is refused without its stated reason`() throws {
            let cases: [(check: Swift.String, stated: Swift.String, logs: Swift.String, other: Swift.String)] = [
                ("validate", #"[{"name":"must-fail","state":"red","detail":"README-161"}]"#, "", #"[{"name":"must-fail","state":"red","detail":"README-presence"}]"#),
                ("readme", #"[{"name":"must-fail","state":"red","README-NOTICE":1}]"#, "", #"[{"name":"must-fail","state":"red","README-NOTICE":0}]"#),
                ("coverage", #"[{"name":"must-fail","state":"red"}]"#, #"{"function":"static MustFail.never()","state":"never executed"}"#, #"[{"name":"must-fail","state":"green"}]"#),
                ("conformances", #"[{"name":"must-fail","state":"red"}]"#, #"{"type":"MustFail","finding":"possible and missing"}"#, #"[{"name":"must-fail","state":"notrun"}]"#),
                (
                    "laws", #"[{"name":"must-fail","state":"red"}]"#,
                    #"{"law":"MustFail.Laws.idle(_:)","state":"never executed"}"# + "\n" + #"{"law":"MustFail.Laws.kept(_:)","state":"executed"}"#,
                    #"[{"name":"must-fail","state":"green"}]"#
                ),
                ("interface", #"[{"name":"must-not-build","state":"notrun","detail":"the package that must fail"}]"#, "", #"[{"name":"must-not-build","state":"green"}]"#),
                ("lint", #"[{"name":"must-fail","rules":[{"rule":"foundation import","findings":1}]}]"#, "", #"[{"name":"must-fail","rules":[]}]"#),
                ("hops", #"[{"name":"must-fail","state":"green","switches":1}]"#, "", #"[{"name":"must-fail","state":"green","switches":0}]"#),
                ("hidden", #"[{"name":"must-fail","state":"green","hidden":1}]"#, "", #"[{"name":"must-fail","state":"notrun"}]"#),
            ]
            for (check, stated, logs, other) in cases {
                let fixture = Rule.Sweep.Fixture(check: check)
                #expect(fixture.judge(check: check, results: try results(stated), logs: logs).failed, "\(check)")
                #expect(!fixture.judge(check: check, results: try results(other), logs: "").failed, "\(check)")
            }
        }

        @Test func `a laws check that sees no law run is refused, though its package is red`() throws {
            let logs = #"{"law":"MustFail.Laws.idle(_:)","state":"never executed"}"# + "\n" + #"{"law":"MustFail.Laws.kept(_:)","state":"never executed"}"#
            #expect(!Rule.Sweep.Fixture.reports.judge(check: "laws", results: try results(#"[{"name":"must-fail","state":"red"}]"#), logs: logs).failed)
        }

        @Test func `the package that does not fail differs only in its source`() {
            for fixture in [Rule.Sweep.Fixture.tests, .build, .allocations] {
                let broken = fixture.files(broken: true)
                let passing = fixture.files(broken: false)
                #expect(broken.map(\.path) == passing.map(\.path))
                #expect(broken.first?.text == passing.first?.text)
                #expect(broken[1].text != passing[1].text)
            }
        }
    }
#endif
