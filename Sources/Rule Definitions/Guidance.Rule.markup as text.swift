#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `markup as text`: Self {
            Self(
                "markup as text",
                statement: "a product writes its pages, styles and drawings with the DSLs (html, css, svg), never as text.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                applies: .shippedTarget,
                check: .detector(
                    sees: "outside tests, `HTML.Raw`, a class name written as a literal attribute, and string literals that "
                        + "hold markup or CSS; what a call looks for in a text it reads is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "raw html",
                        at: "Sources/Census HTML/Footer.swift",
                        "let footer = HTML.Raw(\"<footer class=\\\"site\\\">census</footer>\")"
                    ),
                    .breach(
                        "css literal",
                        at: "Sources/Census HTML/Style.swift",
                        "let style = \"\"\"\n    .survey h1 { font-weight: 600; }\n    @media (max-width: 600px) {}\n    \"\"\""
                    ),
                    .breach(
                        "css joined from literals",
                        at: "Sources/Census HTML/Style.swift",
                        "let sheet = \"body{margin:0}\"\n    + \"@media(prefers-color-scheme:dark){body{color:#fff}}\"\n"
                            + "    + \"nav{margin-bottom:1rem}\""
                    ),
                    .passes(
                        "placeholders in help",
                        at: "Sources/Census Server/Fetch.swift",
                        "let usage = \"Usage: census-server fetch <commit> <path> [--into <text>]\""
                    ),
                    .breach(
                        "class attribute",
                        at: "Sources/Census HTML/Card.swift",
                        "let card = div { title }.attribute(\"class\", \"card\")"
                    ),
                    .passes(
                        "what a reader looks for",
                        at: "Sources/Census Import/Read.swift",
                        "let end = page.firstRange(of: \"</style>\")\nlet parts = page.split(separator: \"</p>\")\n"
                            + "let plain = page.replacing(\"<br/>\", with: \" \")"
                    ),
                    .breach(
                        "what a replacement writes",
                        at: "Sources/Census Import/Write.swift",
                        "let marked = page.replacing(\"census\", with: \"<b>census</b>\")"
                    ),
                    .passes(
                        "dsl and plain text",
                        at: "Sources/Census HTML/Card.swift",
                        "let card = div { h1 { words.title } }.css.fontWeight(.semibold)\n"
                            + "let note = \"Array<Int> is a type; a < b, and {\\\"json\\\": 1}\""
                    ),
                    .outside(
                        "in tests",
                        at: "Tests/Census HTML Tests/Footer Tests.swift",
                        "let expected = \"<p>census</p>\""
                    ),
                ]
            )
        }
    }
#endif
