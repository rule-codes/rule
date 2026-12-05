public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// `assumeIsolated` and `@preconcurrency import` carry a reason (rule-codes/issues#15). Both turn compile-time
    /// isolation into a promise: `assumeIsolated` crashes when the promise is wrong, and `@preconcurrency import`
    /// silences Sendable diagnostics for everything from the module. Tests are not checked.
    public static let `isolation assumption` = Lint.Rule(
        id: "isolation assumption",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "isolation assumption main actor",
                source: "func f() { MainActor.assumeIsolated { model.x = 1 } }",
                path: "Sources/Concurrency Consumer/Model.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "isolation assumption preconcurrency import",
                source: "@preconcurrency import MapKit",
                path: "Sources/Concurrency Consumer/Map.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "isolation assumption in tests",
                source: "func f() { MainActor.assumeIsolated { model.x = 1 } }",
                path: "Tests/Concurrency Consumer Tests/Model.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard concurrencyIsSourceFile(source.file.name.path) else { return [] }
            let visitor = ConcurrencyIsolationAssumptionVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
            return visitor.findings.map { finding in
                concurrencyRecord(
                    finding.position,
                    in: source,
                    severity: severity,
                    identifier: "isolation assumption",
                    message: finding.isImport ? concurrencyPreconcurrencyImportMessage : concurrencyAssumeIsolatedMessage
                )
            }
        }
    )
}

internal let concurrencyAssumeIsolatedMessage: Swift::String =
    "[isolation assumption]: `assumeIsolated` crashes at runtime when the caller is not on that executor. Say why it "
    + "is: `// swift-linter:disable:next isolation assumption` with a `// REASON:` (for example, \"called only from "
    + "the store's own isolation\")."

internal let concurrencyPreconcurrencyImportMessage: Swift::String =
    "[isolation assumption]: `@preconcurrency import` silences Sendable diagnostics for everything from the module. "
    + "Say which declarations need it and link the issue in that module that will remove it: "
    + "`// swift-linter:disable:next isolation assumption` with a `// REASON:`."

internal final class ConcurrencyIsolationAssumptionVisitor: SyntaxVisitor {
    struct Finding {
        let position: AbsolutePosition
        let isImport: Swift::Bool
    }

    var findings: [Finding] = []

    override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
        let preconcurrency = node.attributes.contains { element in
            element.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "preconcurrency"
        }
        if preconcurrency { findings.append(Finding(position: node.positionAfterSkippingLeadingTrivia, isImport: true)) }
        return .skipChildren
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        let name =
            node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
            ?? node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text
        if name == "assumeIsolated" {
            findings.append(Finding(position: node.positionAfterSkippingLeadingTrivia, isImport: false))
        }
        return .visitChildren
    }
}
