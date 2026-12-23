#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Answers {
        @Suite struct Test {
            static let checks = #"[{"repository":"rule-codes/pair","kind":"linux","head":"22","state":"green"}]"#

            @Test(arguments: [checks, #"{"checks":\#(checks)}"#])
            func `an answer that its command can read answers, with the time of its run`(_ text: Swift.String) {
                let row = Rule.Application.Answers.row(.checks, answer: text + "\n" + #"{"run":{"id":1,"at":1000}}"#, said: "", repository: "rule-codes/pair")
                #expect(row == .init(name: "checks", at: 1000))
                #expect(row.line(at: 1000 + 600) == "answers\tchecks\t10 minutes old")
                #expect(row.line(at: 1000 + 10_800) == "answers\tchecks\t3 hours old")
            }

            @Test func `an answer in another form, an empty one and one that does not come are no answers`() {
                func fault(_ question: Question, _ text: Swift.String?) -> Swift.String? {
                    Rule.Application.Answers.row(question, answer: text, said: "curl ended 22", repository: "rule-codes/pair").fault
                }
                #expect(fault(.checks, nil) == "curl ended 22")
                #expect(fault(.checks, "[]\n") != nil)
                #expect(fault(.checks, "<!doctype html>\n") != nil)
                #expect(fault(.placement, #"{"placement":[]}"# + "\n") != nil)
                #expect(fault(.guidance, "{}\n") != nil)
                #expect(fault(.traits, "[]\n") == nil)
            }

            @Test func `an interface gives its own time`() {
                let text = #"{"head":"22","at":500,"symbols":[{"module":"Pair","kind":"struct","name":"Pair"}]}"#
                #expect(Rule.Application.Answers.row(.interface, answer: text + "\n", said: "", repository: "rule-codes/pair").at == 500)
            }

            @Test func `a readiness row without the field ready is ready when it states that nothing is missing`() throws {
                let readiness = try Rule.Application.Tag.Readiness(
                    #"[{"repository":"rule-codes/pair","head":"22","missing":[]},{"repository":"rule-codes/either","head":"11"}]"#
                )
                #expect(readiness.missing("pair", at: "22").isEmpty)
                #expect(readiness.missing("either", at: "11") == ["census: not ready"])
            }
        }
    }
#endif
