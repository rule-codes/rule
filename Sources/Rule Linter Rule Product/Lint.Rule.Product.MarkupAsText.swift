public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// A product writes its pages, styles and drawings with the DSLs (html, css, svg), never as text. Outside tests:
    /// no `HTML.Raw(...)`, no string literal that holds CSS (a selector followed by `{ property: value`, an `@media`
    /// block) or markup (a tag of an HTML or SVG element, such as `<svg width="1">` or `<p>…</p>`; a placeholder
    /// such as `<path>` in a command's help is not one), and no class name passed as a literal string to
    /// `.attribute("class", ...)`. A text joined with `+` from literals is one finding. The packages that implement
    /// the DSLs are not products and are not linted with this rule.
    public static let `markup as text` = Lint.Rule(
        id: "markup as text",
        default: .warning,
        controls: [
            .init(
                id: "markup as text raw html",
                source: "let footer = HTML.Raw(\"<footer class=\\\"site\\\">census</footer>\")",
                path: "Sources/Census HTML/Footer.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "markup as text css literal",
                source: "let style = \"\"\"\n    .survey h1 { font-weight: 600; }\n    @media (max-width: 600px) {}\n    \"\"\"",
                path: "Sources/Census HTML/Style.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "markup as text css joined from literals",
                source: "let sheet = \"body{margin:0}\"\n    + \"@media(prefers-color-scheme:dark){body{color:#fff}}\"\n"
                    + "    + \"nav{margin-bottom:1rem}\"",
                path: "Sources/Census HTML/Style.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "markup as text placeholders in help",
                source: "let usage = \"Usage: census-server fetch <commit> <path> [--into <text>]\"",
                path: "Sources/Census Server/Fetch.swift",
                expectation: .clean
            ),
            .init(
                id: "markup as text class attribute",
                source: "let card = div { title }.attribute(\"class\", \"card\")",
                path: "Sources/Census HTML/Card.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "markup as text dsl and plain text",
                source: "let card = div { h1 { words.title } }.css.fontWeight(.semibold)\n"
                    + "let note = \"Array<Int> is a type; a < b, and {\\\"json\\\": 1}\"",
                path: "Sources/Census HTML/Card.swift",
                expectation: .clean
            ),
            .init(
                id: "markup as text in tests",
                source: "let expected = \"<p>census</p>\"",
                path: "Tests/Census HTML Tests/Footer Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Rule.productObservation(source, severity: severity, identifier: "markup as text") { place in
                guard !place.test else { return nil }
                let visitor = ProductMarkupVisitor(viewMode: .sourceAccurate)
                visitor.walk(source.tree)
                return visitor.found.map { found in
                    (
                        found.position,
                        "[markup as text]: a product writes its pages, styles and drawings with the DSLs (html, css, "
                            + "svg), never as text. `\(place.target)` writes \(found.text); build it with the DSL."
                    )
                }
            }
        }
    )
}
