#if Command
    import JSON
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Probe {
        @Suite struct Test {
            @Test
            func `the probe tests the first head at a commit that does not exist`() throws {
                let heads = try JSON.parse(#"[{"name":"a","owner":"o","sha":"1234"},{"name":"b","sha":"5678"}]"#)
                let work = try #require(Rule.Application.Sweep.Probe.work(heads: heads))
                #expect(work.heads.array?.count == 1)
                #expect(Swift.String(work.heads[0]["name"]) == "a")
                #expect(Swift.String(work.heads[0]["owner"]) == "o")
                #expect(Swift.String(work.heads[0]["sha"]) == Swift.String(repeating: "0", count: 40))
                let part = work.plan["parts"][0]
                #expect(Swift.String(part["id"]) == "probe")
                #expect(part["members"].array?.map { Swift.String($0) } == ["a"])
                #expect(part["tested"].array?.map { Swift.String($0) } == ["a"])
            }

            @Test
            func `no heads give no probe`() throws {
                #expect(Rule.Application.Sweep.Probe.work(heads: try JSON.parse("[]")) == nil)
            }
        }
    }
#endif
