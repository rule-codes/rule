public import Lint
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `recorded reference` = Lint.Rule(
        id: "recorded reference",
        default: .note,
        controls: [
            .init(
                id: "recorded reference written beside the test",
                source: "@Test func `schema`() throws {\n    let url = URL(filePath: #filePath).appending(path: \"schema.sql\")\n"
                    + "    try schema.write(to: url)\n}",
                path: "Tests/Fixture Tests/Schema Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "recorded reference by a snapshot library",
                source: "@Test func `page`() { assertSnapshot(of: page, as: .html, record: true) }",
                path: "Tests/Fixture Tests/Page Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "recorded reference read only",
                source: "@Test func `schema`() throws {\n    let known = try String(contentsOf: URL(filePath: #filePath))\n"
                    + "    #expect(schema == known)\n}",
                path: "Tests/Fixture Tests/Schema Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "recorded reference temporary file",
                source: "@Test func `saves`() throws { try log.write(to: folder); #expect(folder.count == 1) }",
                path: "Tests/Fixture Tests/Log Tests.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard Manifest.Test(source) != nil else { return [] }
            return `Testing Recorded Reference`.found(in: source.tree).map { position in
                source.record(
                    at: position,
                    severity: severity,
                    identifier: "recorded reference",
                    message: "[recorded reference]: this test writes the reference it is compared with, so a wrong "
                        + "result becomes the right answer. Keep the known answer as a literal in the test; only "
                        + "a person's command records one."
                )
            }
        }
    )
}
