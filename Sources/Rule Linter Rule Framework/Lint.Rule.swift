public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `xctest import` = Lint.Rule(
        id: "xctest import",
        default: .warning,
        controls: xctestImportControls + [
            .init(
                id: "xctest import SwiftLint disable",
                source: "// swiftlint:disable:next no_xctest_import\nlet value = 1\n",
                path: "Sources/Framework Core/SwiftLintDisable.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "xctest import other SwiftLint disable",
                source: "// swiftlint:disable:next force_try\nlet value = 1\n",
                path: "Sources/Framework Core/OtherSwiftLintDisable.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            xctestImportRecords(source, severity) + xctestImportDisableRecords(source, severity)
        }
    )

    public static let `xctest import in fork` = Lint.Rule(
        id: Lint.Rule.`xctest import`.id,
        default: Lint.Rule.`xctest import`.severity.default,
        suppression: .next,
        controls: xctestImportControls,
        observe: Lint.Rule.measured { source, severity in
            xctestImportRecords(source, severity)
        }
    )
}

private let xctestImportControls: [Lint.Rule.Control] = [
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
]

private func xctestImportRecords(_ source: borrowing Lint.Source.Parsed, _ severity: Diagnostic.Severity) -> [Diagnostic.Record] {
    Lint.Syntax.collect(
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

private func xctestImportDisableRecords(_ source: borrowing Lint.Source.Parsed, _ severity: Diagnostic.Severity) -> [Diagnostic.Record] {
    var records: [Diagnostic.Record] = []
    for token in source.tree.tokens(viewMode: .sourceAccurate) {
        for (trivia, start) in [
            (token.leadingTrivia, token.position),
            (token.trailingTrivia, token.endPositionBeforeTrailingTrivia),
        ] {
            var position = start
            for piece in trivia {
                defer { position = position.advanced(by: piece.sourceLength.utf8Length) }
                guard case .lineComment(let text) = piece, xctestImportDisablesSwiftLint(text) else { continue }
                records.append(
                    source.record(
                        at: position,
                        severity: severity,
                        identifier: "xctest import",
                        message: xctestImportDisableMessage
                    )
                )
            }
        }
    }
    return records
}

private func xctestImportDisablesSwiftLint(_ text: Swift::String) -> Swift::Bool {
    let body = text.dropFirst(2).drop { $0 == " " || $0 == "\t" }
    guard body.hasPrefix("swiftlint:disable") else { return false }
    let words = body.split(whereSeparator: { $0 == " " || $0 == "\t" })
    return words.dropFirst().contains { $0 == "no_xctest_import" }
}

@usableFromInline
internal let xctestImportMessage: Swift::String =
    "[xctest import] [TEST-001]: rule.codes tests MUST use Swift Testing, "
    + "not XCTest. Replace `import XCTest` + `XCTestCase` subclasses with "
    + "`import Testing` + `@Test` functions inside `@Suite struct Unit {}` "
    + "/ `@Suite struct \\`Edge Case\\` {}`. XCTest also pulls Foundation "
    + "transitively, violating `[PRIM-FOUND-001]` / `[ARCH-LAYER-007]`."

@usableFromInline
internal let xctestImportDisableMessage: Swift::String =
    "[xctest import] [TEST-001]: a `swiftlint:disable` of `no_xctest_import` silences "
    + "SwiftLint's counterpart of this rule, which only a repository of class fork may "
    + "suppress. Remove the directive and the XCTest import it covers."

private func xctestImportIsXCTestModule(_ pathText: Swift::String) -> Swift::Bool {
    let firstComponent = pathText.split(separator: ".").first.map(Swift::String.init) ?? pathText
    return firstComponent == "XCTest"
}
