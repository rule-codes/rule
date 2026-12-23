#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `markup as text Tests` {
            @Test
            func `an svg literal and a closing tag are flagged, generics and comparisons are not`() {
                let findings = Lint.Rule.`markup as text`.findings(
                    """
                    let icon = "<svg viewBox=\\"0 0 16 16\\"></svg>"
                    let end = "text</p>"
                    let type = "Dictionary<String, Int>"
                    let compare = "a<b"
                    """,
                    at: "Sources/Census HTML/Icon.swift"
                )
                #expect(findings.count == 2)
            }

            @Test
            func `a selector with a property is CSS, braces of a format are not`() {
                let findings = Lint.Rule.`markup as text`.findings(
                    "let a = \"button:hover{color:red}\"\nlet b = \"{0} of {1}\"",
                    at: "Sources/Census HTML/Style.swift"
                )
                #expect(findings.count == 1)
            }
        }
    }
#endif
