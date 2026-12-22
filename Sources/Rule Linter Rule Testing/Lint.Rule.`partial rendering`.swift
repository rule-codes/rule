public import Lint
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `partial rendering` = Lint.Rule(
        id: "partial rendering",
        default: .note,
        controls: [
            .init(
                id: "partial rendering contains",
                source: "@Test func `page`() throws {\n    let html = try String(page)\n    #expect(html.contains(\"<p>\"))\n}",
                path: "Tests/Fixture Tests/Page Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "partial rendering prefix of a statement",
                source: "@Test func `query`() { #expect(render(query).sql.hasPrefix(\"SELECT\")) }",
                path: "Tests/Fixture Tests/Query Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "partial rendering text that holds markup",
                source: "@Test func `page`() { #expect(output.contains(\"<p>\")); #expect(output.contains(\"One\")) }",
                path: "Tests/Fixture Tests/Page Tests.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "partial rendering whole text",
                source: "@Test func `page`() throws {\n    let html = try String(page)\n    #expect(html == \"<p>One</p>\")\n}",
                path: "Tests/Fixture Tests/Page Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "partial rendering error message and collection",
                source: "@Test func `a`() { #expect(error.message.contains(\"<p> is not closed\")); #expect(names.contains(\"Ada\")) }",
                path: "Tests/Fixture Tests/Page Tests.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard Manifest.Test(source) != nil else { return [] }
            return `Testing Partial Rendering`.found(in: source.tree).map { position, name in
                source.record(
                    at: position,
                    severity: severity,
                    identifier: "partial rendering",
                    message: "[partial rendering]: `\(name)` checks a piece of rendered text and passes whatever stands "
                        + "around it. Compare the whole text with a literal: `#expect(text == \"\"\"…\"\"\")`."
                )
            }
        }
    )
}
