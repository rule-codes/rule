public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `xcuitest reference` = Lint.Rule(
        id: "xcuitest reference",
        default: .warning,
        controls: [
            .init(
                id: "xcuitest reference application",
                source: "let application = XCUIApplication()",
                path: "Tests/Example UI Tests/Launch Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "xcuitest reference lawful Swift Testing suite",
                source: "import Testing\n@Suite struct Launch { @Test func starts() {} }",
                path: "Tests/Example UI Tests/Launch Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "xcuitest reference inside Swift Testing near miss",
                source: "import Testing\n@Test func starts() { _ = XCUIElement.self }",
                path: "Tests/Example UI Tests/Launch Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "xcuitest reference element query",
                source: "let query: XCUIElementQuery",
                path: "Tests/Example UI Tests/Query Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "xcuitest reference XCTest import",
                source: "import XCTest",
                path: "Tests/Example UI Tests/Launch Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "xcuitest reference outside UI test target",
                source: "let application = XCUIApplication()",
                path: "Tests/Example Tests/Launch Tests.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard frameworkXCUITestIsUITestTarget(source.file.name.path) else { return [] }
            var matches: [Diagnostic.Record] = []
            for node in Lint.Syntax.collect(
                ImportDeclSyntax.self,
                in: source.tree,
                where: { $0.path.trimmedDescription.split(separator: ".").first == "XCTest" }
            ) {
                matches.append(
                    source.record(
                        at: node.path.positionAfterSkippingLeadingTrivia,
                        severity: severity,
                        identifier: "xcuitest reference",
                        message: frameworkXCUITestMessage
                    )
                )
            }
            for token in source.tree.tokens(viewMode: .sourceAccurate) {
                guard case .identifier = token.tokenKind,
                    frameworkXCUITestNames.contains(token.text)
                else { continue }
                matches.append(
                    source.record(
                        at: token.positionAfterSkippingLeadingTrivia,
                        severity: severity,
                        identifier: "xcuitest reference",
                        message: frameworkXCUITestMessage
                    )
                )
            }
            return matches
        }
    )
}

@usableFromInline
internal let frameworkXCUITestMessage: Swift::String =
    "[xcuitest reference] [TEST-XCUITEST]: in a test target whose directory "
    + "name ends in ` UI Tests`, do not import `XCTest` or use an identifier "
    + "exactly equal to `XCUIApplication`, `XCUIElement`, or `XCUIElementQuery`; "
    + "UI tests use only Swift Testing's `@Test` and `@Suite`."

private let frameworkXCUITestNames: Swift::Set<Swift::String> = [
    "XCUIApplication", "XCUIElement", "XCUIElementQuery",
]

private func frameworkXCUITestIsUITestTarget(_ filePath: Swift::String) -> Swift::Bool {
    let components = filePath.split(whereSeparator: { $0 == "/" || $0 == "\\" })
    guard let tests = components.lastIndex(of: "Tests") else { return false }
    let target = components.index(after: tests)
    guard target < components.endIndex else { return false }
    return components[target].hasSuffix(" UI Tests")
}
