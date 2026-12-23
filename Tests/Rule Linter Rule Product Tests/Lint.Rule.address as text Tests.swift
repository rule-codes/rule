#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `address as text Tests` {
            @Test
            func `an own address as an action, a source and a joined link is flagged`() {
                let findings = Lint.Rule.`address as text`.findings(
                    """
                    let rename = form { fields }.attribute("action", "/account/passkey/rename")
                    let logo = img().attribute("src", "/style/logo.svg")
                    let item = HTML.a(href: .init(value: "/survey/\\(id)")) { title }
                    let signIn = HTML.a(href: .init(value: "/sign-in?" + query(context))) { words.signIn }
                    """,
                    at: "Sources/Identity HTML/Account.swift"
                )
                #expect(findings.count == 4)
            }

            @Test
            func `another site's address with a scheme passes`() {
                let findings = Lint.Rule.`address as text`.findings(
                    """
                    let fleet = HTML.a(href: .init(value: "https://rule.codes/repositories")) { words.fleet }
                    let mail = a(href: "mailto:help@example.com") { words.help }
                    let font = link { }.attribute("href", "//fonts.example.com/inter.css")
                    """,
                    at: "Sources/Identity HTML/Footer.swift"
                )
                #expect(findings.isEmpty)
            }

            @Test
            func `an address printed through the router passes`() {
                let findings = Lint.Rule.`address as text`.findings(
                    """
                    let rename = form { fields }.attribute("action", Route.renamePasskey.address)
                    let home = HTML.a(href: .init(value: Route.home.address)) { words.home }
                    let label = div { words.title }.attribute("title", "/ is the root")
                    """,
                    at: "Sources/Identity HTML/Account.swift"
                )
                #expect(findings.isEmpty)
            }

            @Test
            func `every control holds`() {
                for control in Lint.Rule.`address as text`.controls {
                    let observation = Lint.Rule.`address as text`.observation(control.source, at: control.path.underlying)
                    #expect(observation.applicability == control.applicability, "\(control.id.underlying)")
                    #expect(observation.findings.count == control.expectation.count, "\(control.id.underlying)")
                }
            }
        }
    }
#endif
