public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `xctest case` = Lint.Rule(
        id: "xctest case",
        default: .warning,
        controls: xctestCaseControls,
        observe: Lint.Rule.measured { source, severity in
            xctestCaseRecords(source, severity)
        }
    )

    public static let `xctest case in fork` = Lint.Rule(
        id: Lint.Rule.`xctest case`.id,
        default: Lint.Rule.`xctest case`.severity.default,
        suppression: .next,
        controls: xctestCaseControls,
        observe: Lint.Rule.measured { source, severity in
            xctestCaseRecords(source, severity)
        }
    )
}

private let xctestCaseControls: [Lint.Rule.Control] = [
    .init(
        id: "xctest case subclass",
        source: "final class Fixture: XCTestCase {}",
        path: "Sources/Framework Core/XCTestSubclass.swift",
        expectation: .findings(1)
    ),
    .init(
        id: "xctest case Testing suite",
        source: "@Suite struct Fixture {}",
        path: "Sources/Framework Core/TestingSuite.swift",
        expectation: .clean
    ),
    .init(
        id: "xctest case text",
        source: "let text = \"class Fixture: XCTestCase {}\"",
        path: "Sources/Framework Core/XCTestText.swift",
        expectation: .clean
    ),
]

private func xctestCaseRecords(_ source: borrowing Lint.Source.Parsed, _ severity: Diagnostic.Severity) -> [Diagnostic.Record] {
    Lint.Syntax.collect(
        ClassDeclSyntax.self,
        in: source.tree,
        where: { $0.inheritanceClause?.inheritedTypes.contains { xctestCaseIsXCTestCase($0.type) } == true }
    ).map { node in
        source.record(
            at: node.name.positionAfterSkippingLeadingTrivia,
            severity: severity,
            identifier: "xctest case",
            message: xctestCaseMessage
        )
    }
}

private func xctestCaseIsXCTestCase(_ type: TypeSyntax) -> Swift::Bool {
    if let identifier = type.as(IdentifierTypeSyntax.self) {
        return identifier.name.text == "XCTestCase"
    }
    guard let member = type.as(MemberTypeSyntax.self) else { return false }
    return member.name.text == "XCTestCase" && member.baseType.trimmedDescription == "XCTest"
}

@usableFromInline
internal let xctestCaseMessage: Swift::String =
    "[xctest case] [TEST-001]: tests use Swift Testing `@Suite` and `@Test`, "
    + "not `XCTestCase` subclasses."
