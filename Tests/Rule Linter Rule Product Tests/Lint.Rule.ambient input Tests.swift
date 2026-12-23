#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `ambient input Tests` {
            @Test
            func `each clock, identifier and generator made in a root target is flagged`() {
                let findings = Lint.Rule.`ambient input`.findings(
                    """
                    var generator = SystemRandomNumberGenerator()
                    let clock = ContinuousClock()
                    let id = Foundation.UUID()
                    let pick = [1, 2].randomElement(using: &generator)
                    let at = Date(timeIntervalSince1970: 0)
                    """,
                    at: "Sources/Census Store/Store.swift"
                )
                #expect(findings.count == 3)
            }

            @Test
            func `a test's own input is counted as a note, in a product and in a library`() {
                for rule in [Lint.Rule.`ambient input`, .`ambient input in tests`] {
                    let findings = rule.observation("let now = Date()", at: "Tests/Census Tests/T.swift").findings
                    #expect(findings.map(\.severity) == [.note])
                    #expect(findings.map(\.identifier) == ["ambient input"])
                }
            }
        }
    }
#endif
