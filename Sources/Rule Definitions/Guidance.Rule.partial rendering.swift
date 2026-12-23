#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `partial rendering`: Self {
            Self(
                "partial rendering",
                statement: "A test of rendered text compares the whole text with a literal.",
                reason: "A check of a piece of rendered text passes whatever stands around it.",
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "piece",
                        "`‹name›` checks a piece of rendered text and passes whatever stands around it. Compare the whole text with a "
                            + "literal: `#expect(text == \"\"\"…\"\"\")`."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "a `contains`, `hasPrefix` or `hasSuffix` in an expectation of a test file, on rendered text or on text also "
                        + "checked for markup; a named error message is not marked as markup",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "contains",
                        at: "Tests/Fixture Tests/Page Tests.swift",
                        "@Test func `page`() throws {\n    let html = try String(page)\n    #expect(html.contains(\"<p>\"))\n}"
                    ),
                    .breach(
                        "prefix of a statement",
                        at: "Tests/Fixture Tests/Query Tests.swift",
                        "@Test func `query`() { #expect(render(query).sql.hasPrefix(\"SELECT\")) }"
                    ),
                    .breach(
                        "text that holds markup",
                        at: "Tests/Fixture Tests/Page Tests.swift",
                        count: 2,
                        "@Test func `page`() { #expect(output.contains(\"<p>\")); #expect(output.contains(\"One\")) }"
                    ),
                    .passes(
                        "whole text",
                        at: "Tests/Fixture Tests/Page Tests.swift",
                        "@Test func `page`() throws {\n    let html = try String(page)\n    #expect(html == \"<p>One</p>\")\n}"
                    ),
                    .passes(
                        "error message and collection",
                        at: "Tests/Fixture Tests/Page Tests.swift",
                        "@Test func `a`() { #expect(error.message.contains(\"<p> is not closed\")); #expect(names.contains(\"Ada\")) }"
                    ),
                ]
            )
        }
    }
#endif
