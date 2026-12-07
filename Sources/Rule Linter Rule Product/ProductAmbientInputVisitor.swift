internal import SwiftSyntax

/// Finds the clock, identifiers and randomness made in place: `Date()`, `Date.now`, `UUID()`, `ContinuousClock()`,
/// `SuspendingClock()`, `ContinuousClock.now`, `Date(timeIntervalSinceNow:)`, `SystemRandomNumberGenerator`, and
/// `.random(…)`, `.randomElement()`, `.shuffled()` or `.shuffle()` without `using:`.
internal final class ProductAmbientInputVisitor: SyntaxVisitor {
    var found: [(position: AbsolutePosition, text: Swift::String)] = []

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        var callee = node.calledExpression.trimmedDescription
        if callee.hasSuffix(".init") { callee.removeLast(".init".count) }
        let made = ["Date", "UUID", "ContinuousClock", "SuspendingClock", "Foundation.Date", "Foundation.UUID"]
        if made.contains(callee), node.arguments.isEmpty, node.trailingClosure == nil {
            found.append((node.positionAfterSkippingLeadingTrivia, callee + "()"))
        }
        if callee == "Date" || callee == "Foundation.Date",
            node.arguments.first?.label?.text == "timeIntervalSinceNow"
        {
            found.append((node.positionAfterSkippingLeadingTrivia, "Date(timeIntervalSinceNow:)"))
        }
        let drawn = ["random", "randomElement", "shuffled", "shuffle"]
        if let member = node.calledExpression.as(MemberAccessExprSyntax.self),
            drawn.contains(member.declName.baseName.text),
            !node.arguments.contains(where: { $0.label?.text == "using" })
        {
            let name = member.declName.baseName.text
            let labels = node.arguments.map { ($0.label?.text ?? "_") + ":" }.joined()
            found.append((node.positionAfterSkippingLeadingTrivia, "." + name + "(" + labels + ")"))
        }
        return .visitChildren
    }

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        let clocks = [
            "Date", "Foundation.Date", "ContinuousClock", "SuspendingClock", "ContinuousClock.Instant",
            "SuspendingClock.Instant",
        ]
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
