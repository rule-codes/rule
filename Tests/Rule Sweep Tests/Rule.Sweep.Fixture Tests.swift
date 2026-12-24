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
        }

        @Test func `a red for the stated reason is a failure, a green or another red is not`() throws {
            let fixture = Rule.Sweep.Fixture.tests
            #expect(fixture.judge(results: try results(#"[{"name":"must-fail","state":"red","detail":"a test fails: the package that must fail"}]"#), logs: "").failed)
            #expect(fixture.judge(results: try results(#"[{"name":"must-fail","state":"red","detail":"a test fails"}]"#), logs: "✘ the package that must fail").failed)
            #expect(!fixture.judge(results: try results(#"[{"name":"must-fail","state":"red","detail":"no such module"}]"#), logs: "").failed)
            #expect(!fixture.judge(results: try results(#"[{"name":"must-fail","state":"green","detail":"its tests pass"}]"#), logs: "the package that must fail").failed)
            #expect(!fixture.judge(results: [], logs: "the package that must fail").failed)
        }

        @Test func `an allocation count fails as stated only with a call over its limit`() throws {
            let fixture = Rule.Sweep.Fixture.allocations
            #expect(fixture.judge(results: try results(#"[{"name":"must-fail","state":"red","over":1,"detail":""}]"#), logs: "").failed)
            #expect(!fixture.judge(results: try results(#"[{"name":"must-fail","state":"red","detail":"did not build"}]"#), logs: "").failed)
            #expect(!fixture.judge(results: try results(#"[{"name":"must-fail","state":"green","over":0,"detail":""}]"#), logs: "").failed)
        }

        @Test func `a sweep with no green and no red measured only when nothing planned was left`() throws {
            #expect(Rule.Sweep.Fixture.measured(results: try results(#"[{"state":"notrun"},{"state":"red"}]"#), planned: true))
            #expect(!Rule.Sweep.Fixture.measured(results: try results(#"[{"state":"notrun"},{"state":"excepted"}]"#), planned: true))
            #expect(!Rule.Sweep.Fixture.measured(results: [], planned: true))
            #expect(Rule.Sweep.Fixture.measured(results: try results(#"[{"state":"offplatform"}]"#), planned: true))
            #expect(Rule.Sweep.Fixture.measured(results: [], planned: false))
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
