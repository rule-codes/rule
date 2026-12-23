public import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `field copies` = Lint.Rule(
        id: "field copies",
        default: .note,
        controls: [
            .init(
                id: "field copies in an initializer",
                source:
                    "struct S { init(a: Int, b: Int, c: Int, d: Int, e: Int) { self.a = a; self.b = b; self.c = c; self.d = d; self.e = e } }",
                path: "Sources/Idiom Core/Value.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "field copies in an argument list",
                source: "@Table struct R {}; func f(_ r: R) -> V { V(a: r.a, b: r.b, c: .init(r.c), d: r.d, e: r.e) }",
                path: "Sources/Idiom Core/Row.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "field copies between two values",
                source: "func f(_ r: R) -> V { V(a: r.a, b: r.b, c: r.c, d: r.d, e: r.e) }",
                path: "Sources/Idiom Core/Value Copy.swift",
                expectation: .clean
            ),
            .init(
                id: "field copies of four fields",
                source: "@Table struct R {}; func f(_ r: R) -> V { V(a: r.a, b: r.b, c: r.c, d: r.d) }",
                path: "Sources/Idiom Core/Four.swift",
                expectation: .clean
            ),
            .init(
                id: "field copies in a test target",
                source: "func f(_ r: R) -> V { V(a: r.a, b: r.b, c: r.c, d: r.d, e: r.e) }",
                path: "Tests/Idiom Core Tests/Row Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard !Lint.Scope.Target.isTest(source.path), !source.path.description.contains("/Generated/") else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            return Lint.Rule.Observation(
                findings: Idiom.Copy.rows(in: source.tree).map { row in
                    source.record(at: row.first, severity: severity, identifier: "field copies", message: row.message)
                },
                coverage: .measured,
                applicability: .applicable
            )
        }
    )
}
