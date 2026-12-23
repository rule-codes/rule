#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Concurrency

    extension `Lint.Rule Tests` {
        @Suite struct `state split across await Tests` {
            static func findings(_ body: Swift::String, members: Swift::String = "var count = 0\nvar frames: [Int] = []") -> Swift::Int {
                `Lint.Rule Tests`.findings(Lint.Rule.`state split across await`, "actor A {\n\(members)\nfunc f() async {\n\(body)\n} }")
            }

            @Test func `a write after an await of a value read before it is a finding`() {
                #expect(Self.findings("let n = count; await work(); count = n + 1") == 1)
                #expect(Self.findings("let n = self.count; await work(); self.count = n + 1") == 1)
                #expect(Self.findings("if count > 0 { await work() }; count = 0") == 1)
                #expect(Self.findings("let i = frames.count - 1; await load(); frames[i] = 2") == 1)
                #expect(Self.findings("guard !frames.isEmpty else { return }; await load(); frames = []") == 1)
            }

            @Test func `an index copied before an await is a finding`() {
                #expect(Self.findings("let i = frames.count - 1; await load(); use(frames[i])") == 1)
                #expect(Self.findings("let i = frames.count - 1; await load(); let j = frames.count; use(frames[i])") == 0)
            }

            @Test func `a synchronous step and a re-read are not`() {
                #expect(Self.findings("count += 1; await work()") == 0)
                #expect(Self.findings("await work(); let n = count; count = n + 1") == 0)
                #expect(Self.findings("let n = count; await work(); count = count + n") == 0)
                #expect(Self.findings("let n = count; count = n + 1; await work(); count = 0") == 0)
                #expect(Self.findings("await work(); count = 0") == 0)
                #expect(Self.findings("let n = count; Task { await work(); count = n }") == 0)
            }

            @Test func `a parameter or local of the same name is not state`() {
                #expect(Self.findings("var count = 0; let n = count; await work(); count = n") == 0)
            }

            @Test func `nonisolated methods, classes and isolated parameters`() {
                #expect(
                    `Lint.Rule Tests`.findings(
                        Lint.Rule.`state split across await`,
                        "final class C { var count = 0\nfunc f() async { let n = count; await work(); count = n + 1 } }"
                    ) == 0
                )
                #expect(
                    `Lint.Rule Tests`.findings(
                        Lint.Rule.`state split across await`,
                        "actor A { var count = 0 }\nextension A { func f() async { let n = count; await work(); count = n + 1 } }"
                    ) == 1
                )
                #expect(
                    `Lint.Rule Tests`.findings(
                        Lint.Rule.`state split across await`,
                        "func f(_ a: isolated A) async { let n = a.count; await work(); a.count = n + 1 }"
                    ) == 1
                )
            }

            @Test func `the rule's controls hold`() {
                for outcome in Lint.Rule.`state split across await`.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }
#endif
