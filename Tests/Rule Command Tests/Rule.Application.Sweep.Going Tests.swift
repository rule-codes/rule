#if Command
    import JSON
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Going {
        @Suite struct Test {
            @Test
            func `only a run below this one is still going`() throws {
                let answer = try JSON.parse(#"{"workflow_runs":[{"id":30,"html_url":"u30"},{"id":10,"html_url":"u10"},{"id":20,"html_url":"u20"}]}"#)
                #expect(Rule.Application.Sweep.Going.earlier(answer, before: 20) == ["u10"])
                #expect(Rule.Application.Sweep.Going.earlier(try JSON.parse("{}"), before: 20).isEmpty)
            }

            @Test
            func `a run of named repositories or of a list holds up no sweep of the fleet`() throws {
                let answer = try JSON.parse(
                    #"{"workflow_runs":[{"id":4,"html_url":"u4","display_title":"sweep-linux of the list 0a1b"},{"id":3,"html_url":"u3","display_title":"sweep-linux of named repositories"},{"id":2,"html_url":"u2","display_title":"sweep-linux"}]}"#
                )
                #expect(Rule.Application.Sweep.Going.earlier(answer) == ["u2"])
            }
        }
    }
#endif
