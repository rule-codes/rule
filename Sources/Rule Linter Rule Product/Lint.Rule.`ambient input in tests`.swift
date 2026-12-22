public import Lint
internal import Linter_Rule_Scope
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `ambient input in tests` = Lint.Rule(
        id: "ambient input",
        default: .note,
        controls: [
            .init(
                id: "ambient input date and draw in a test",
                source: "@Test func `opens`() { let now = Date(); #expect(Session(at: now, id: .random(in: 0...9)).isOpen) }",
                path: "Tests/Census Tests/Session Tests.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "ambient input environment in a test",
                source: "@Test func `connects`() { #expect(ProcessInfo.processInfo.environment[\"HOST\"] == nil) }",
                path: "Tests/Census Tests/Session Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "ambient input known values in a test",
                source: "@Test func `opens`() { #expect(Session(at: Date(timeIntervalSince1970: 0)).isOpen) }",
                path: "Tests/Census Tests/Session Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "ambient input in an owner's live tests",
                source: "@Test func `connects`() { #expect(getenv(\"HOST\") != nil) }",
                path: "Tests/Census Live Tests/Session Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "ambient input in a source file",
                source: "let now = Date()",
                path: "Sources/Census/Session.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, _ in
            Lint.Rule.ambientInputs(ofTest: source)
                ?? Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
        }
    )

    internal static func ambientInputs(
        ofTest source: borrowing Lint.Source.Parsed
    ) -> Lint.Rule.Observation? {
        guard let test = Manifest.Test(source) else { return nil }
        guard !test.live else { return Lint.Rule.Observation(findings: [], coverage: .measured) }
        let found = ProductAmbientInputVisitor.found(in: source.tree) + ProductAmbientInputVisitor.read(in: source.tree)
        var records: [Diagnostic.Record] = []
        for input in found {
            records.append(
                Lint.Scope.record(
                    at: input.position,
                    in: source,
                    severity: .note,
                    identifier: "ambient input",
                    message: "[ambient input] [E1]: a test with its own time, chance or environment is a different test on "
                        + "each run. `\(input.text)` makes one; write a known value, a seeded generator or a test clock."
                )
            )
        }
        return Lint.Rule.Observation(findings: records, coverage: .measured)
    }
}
