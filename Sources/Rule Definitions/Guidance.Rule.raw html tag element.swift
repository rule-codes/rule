#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `raw html tag element`: Self {
            Self(
                "raw html tag element",
                statement: "A tag that `HTML` has a typed element for is written with that element, not `HTML.Tag.Element`.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init("typed element", "use the typed `HTML.‹tag›` element instead of `HTML.Tag.Element(tag: \"‹tag›\")`.")
                ],
                applies: .always,
                check: .detector(sees: "an `HTML.Tag.Element(tag:)` call whose literal tag has a typed element", repair: .cheap),
                examples: [
                    .breach(
                        "input",
                        at: "Sources/Product HTML/Page.swift",
                        #"let x = HTML.Tag.Element<Never>(tag: "input")"#
                    ),
                    .breach(
                        "form",
                        at: "Sources/Product HTML/Page.swift",
                        #"let x = HTML.Tag.Element(tag: "form") { "ok" }"#
                    ),
                    .passes(
                        "custom element",
                        at: "Sources/Product HTML/Page.swift",
                        #"let x = HTML.Tag.Element(tag: "my-widget") { "ok" }"#
                    ),
                    .passes(
                        "typed",
                        at: "Sources/Product HTML/Page.swift",
                        #"let x = HTML.input.hidden(name: "class", value: .init("atom"))"#
                    ),
                ]
            )
        }
    }
#endif
