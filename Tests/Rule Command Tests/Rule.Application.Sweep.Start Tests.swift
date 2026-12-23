#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Start {
        @Suite struct Test {
            @Test
            func `a pin is named as owner and name in lower case, without the site or .git`() {
                #expect(Rule.Application.Sweep.Start.normal("https://github.com/Rule-Codes/JSON.git") == "rule-codes/json")
                #expect(Rule.Application.Sweep.Start.normal("https://github.com/rule-codes/yaml") == "rule-codes/yaml")
            }

            @Test
            func `a moved repository hits the server's graph when it is a pin or this repository`() {
                let pins = ["rule-codes/json", "rule-codes/yaml"]
                #expect(Rule.Application.Sweep.Start.hit(moved: ["rule-codes/JSON", "rule-codes/other"], pins: pins) == ["rule-codes/json"])
                #expect(Rule.Application.Sweep.Start.hit(moved: ["rule-codes/.github"], pins: []) == ["rule-codes/.github"])
                #expect(Rule.Application.Sweep.Start.hit(moved: ["rule-codes/other"], pins: pins).isEmpty)
            }

            @Test
            func `the moved names are read from a JSON array, and from nothing else`() {
                #expect(Rule.Application.Sweep.Start.names(#"["o/a","o/b"]"#) == ["o/a", "o/b"])
                #expect(Rule.Application.Sweep.Start.names("").isEmpty)
            }

            @Test
            func `pins that cannot be read are nil`() {
                #expect(Rule.Application.Sweep.Start.pinned("") == nil)
                #expect(Rule.Application.Sweep.Start.pinned("work/no such file.resolved") == nil)
            }
        }
    }
#endif
