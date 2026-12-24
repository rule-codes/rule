#if Command
    import JSON
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Fixture {
        @Suite struct Test {
            @Test
            func `the work of the fixture names one package in one part and one shard`() throws {
                let work = Rule.Application.Sweep.Fixture.work(shas: [("must-fail", "1234")])
                #expect(work.map(\.name) == ["heads.json", "graph.json", "plan.json", "checks.json", "lint.json", "hops.json", "hidden.json"])
                #expect(Swift.String(work[0].json[0]["sha"]) == "1234")
                #expect(Swift.String(work[2].json["parts"][0]["id"]) == "fixture")
                #expect(work[3].json["shards"][0].array?.map { Swift.String($0) } == ["must-fail"])
            }
        }
    }
#endif
