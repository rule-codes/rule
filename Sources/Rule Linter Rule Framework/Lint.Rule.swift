public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `xctest import` = Lint.Rule(
        id: "xctest import",
        default: .warning,
        controls: [
            .init(
                id: "xctest import XCTest",
                source: "import XCTest",
                path: "Sources/Framework Core/XCTestImport.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "xctest import Testing",
                source: "import Testing",
                path: "Sources/Framework Core/TestingImport.swift",
                expectation: .clean
            ),
            .init(
                id: "xctest import XCTestHelpers",
                source: "import XCTestHelpers",
                path: "Sources/Framework Core/XCTestHelpersImport.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            return Lint.Syntax.collect(
                ImportDeclSyntax.self,
                in: source.tree,
                where: { xctestImportIsXCTestModule($0.path.trimmedDescription) }
            ).map { node in
                source.record(
                    at: node.path.positionAfterSkippingLeadingTrivia,
                    severity: severity,
                    identifier: "xctest import",
                    message: xctestImportMessage
                )
            }
        }
    )

    public static let `xctest import in fork` = Lint.Rule(
        id: Lint.Rule.`xctest import`.id,
        default: Lint.Rule.`xctest import`.severity.default,
        suppression: .next,
        controls: Lint.Rule.`xctest import`.controls,
        observe: Lint.Rule.`xctest import`.observe
    )
}

@usableFromInline
internal let xctestImportMessage: Swift::String =
    "[xctest import] [TEST-001]: rule.codes tests MUST use Swift Testing, "
    + "not XCTest. Replace `import XCTest` + `XCTestCase` subclasses with "
    + "`import Testing` + `@Test` functions inside `@Suite struct Unit {}` "
    + "/ `@Suite struct \\`Edge Case\\` {}`. XCTest also pulls Foundation "
    + "transitively, violating `[PRIM-FOUND-001]` / `[ARCH-LAYER-007]`."

private func xctestImportIsXCTestModule(_ pathText: Swift::String) -> Swift::Bool {
    let firstComponent = pathText.split(separator: ".").first.map(Swift::String.init) ?? pathText
    return firstComponent == "XCTest"
}
