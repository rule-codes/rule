#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `address as text`: Self {
            Self(
                "address as text",
                statement: "a site prints its own addresses through its http-router router, so a path changed in the router changes "
                    + "every link and form.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                applies: .shippedTarget,
                check: .detector(
                    sees: "outside tests, a string that starts with one slash, alone, joined or wrapped in one call, written "
                        + "as an `action`, `href` or `src` attribute or as the `href` of a link; an address of another site is "
                        + "passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "form action",
                        at: "Sources/Identity HTML/Passkey.swift",
                        "let form = form { fields }.attribute(\"action\", \"/account/passkey/rename\")"
                    ),
                    .breach(
                        "link joined with a query",
                        at: "Sources/Identity HTML/Header.swift",
                        "let link = HTML.a(href: .init(value: \"/sign-in?\" + query(context))) { words.signIn }"
                    ),
                    .passes(
                        "through the route",
                        at: "Sources/Identity HTML/Passkey.swift",
                        "let form = form { fields }.attribute(\"action\", Route.renamePasskey.address)\n"
                            + "let home = HTML.a(href: .init(value: Route.home.address)) { words.home }"
                    ),
                    .passes(
                        "another site",
                        at: "Sources/Identity HTML/Footer.swift",
                        "let link = HTML.a(href: .init(value: \"https://rule.codes/repositories\")) { words.fleet }\n"
                            + "let font = link { }.attribute(\"href\", \"//fonts.example.com/inter.css\")"
                    ),
                    .outside(
                        "in tests",
                        at: "Tests/Identity HTML Tests/Passkey Tests.swift",
                        "let form = form { fields }.attribute(\"action\", \"/account/passkey/rename\")"
                    ),
                ]
            )
        }
    }
#endif
