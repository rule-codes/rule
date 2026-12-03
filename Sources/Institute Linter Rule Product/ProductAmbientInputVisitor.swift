internal import SwiftSyntax

/// Finds the clock, identifiers and randomness made in place: `Date()`, `Date.now`, `UUID()`, `ContinuousClock()`,
/// `SuspendingClock()`, `ContinuousClock.now`, `SystemRandomNumberGenerator` and `.random(in:)` without `using:`.
internal final class ProductAmbientInputVisitor: SyntaxVisitor {
    var found: [(position: AbsolutePosition, text: Swift::String)] = []

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        let callee = node.calledExpression.trimmedDescription
        let made = ["Date", "UUID", "ContinuousClock", "SuspendingClock", "Foundation.Date", "Foundation.UUID"]
        if made.contains(callee), node.arguments.isEmpty, node.trailingClosure == nil {
            found.append((node.positionAfterSkippingLeadingTrivia, callee + "()"))
        }
        if let member = node.calledExpression.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "random",
            node.arguments.first?.label?.text == "in", !node.arguments.contains(where: { $0.label?.text == "using" })
        {
            found.append((node.positionAfterSkippingLeadingTrivia, ".random(in:)"))
        }
        return .visitChildren
    }

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        let clocks = ["Date", "Foundation.Date", "ContinuousClock", "SuspendingClock", "ContinuousClock.Instant",
            "SuspendingClock.Instant"]
        if node.declName.baseName.text == "now", let base = node.base?.trimmedDescription, clocks.contains(base) {
            found.append((node.positionAfterSkippingLeadingTrivia, base + ".now"))
        }
        return .visitChildren
    }

    override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
        if node.baseName.text == "SystemRandomNumberGenerator" {
            found.append((node.positionAfterSkippingLeadingTrivia, "SystemRandomNumberGenerator"))
        }
        return .visitChildren
    }

    override func visit(_ node: IdentifierTypeSyntax) -> SyntaxVisitorContinueKind {
        if node.name.text == "SystemRandomNumberGenerator" {
            found.append((node.positionAfterSkippingLeadingTrivia, "SystemRandomNumberGenerator"))
        }
        return .visitChildren
    }
}
