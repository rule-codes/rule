#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Linter_Rule_Structure
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `raw html tag element Tests` {
            static func findings(_ source: Swift::String, file: Swift::String = "Sources/Product HTML/Page.swift") -> [Diagnostic.Record] {
                Lint.Rule.`raw html tag element`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
            }

            @Test
            func `flags raw HTML.Tag.Element for standard HTML tags`() {
                let findings = Self.findings(
                    """
                    let a = HTML.Tag.Element<Never>(tag: "input")
                    let b = HTML.Tag.Element(tag: "form") { "ok" }
                    let c = HTML.Tag.Element(tag: "section") { "ok" }
                    """
                )
                #expect(findings.count == 3)
                #expect(findings[0].message.contains("HTML.input"))
                #expect(findings[1].message.contains("HTML.form"))
                #expect(findings[2].message.contains("HTML.section"))
            }

            @Test
            func `allows custom elements and typed HTML elements`() {
                let findings = Self.findings(
                    """
                    let custom = HTML.Tag.Element(tag: "my-widget") { "ok" }
                    let typed = HTML.input.hidden(name: "class", value: .init("atom"))
                    """
                )
                #expect(findings.isEmpty)
            }
        }
    }
#endif
