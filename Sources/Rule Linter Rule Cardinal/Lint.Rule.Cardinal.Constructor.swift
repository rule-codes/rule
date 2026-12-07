public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `zero or one literal` = Lint.Rule(
        id: "zero or one literal",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "zero or one literal cardinal zero",
                source: "let value = Cardinal(0)",
                path: "Sources/Cardinal Consumer/CardinalZero.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "zero or one literal cardinal two",
                source: "let value = Cardinal(2)",
                path: "Sources/Cardinal Consumer/CardinalTwo.swift",
                expectation: .clean
            ),
            .init(
                id: "zero or one literal other type",
                source: "let value = Ordinal(1)",
                path: "Sources/Cardinal Consumer/OrdinalOne.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            if Lint.Brand.owned(["Cardinal"], in: source) { return [] }
            let visitor = CardinalConstructorVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            )
            visitor.walk(source.tree)
            return visitor.matches
        },
        repair: { source in
            if Lint.Brand.owned(["Cardinal"], in: source) { return .unchanged }
            let rewriter = CardinalConstructorRewriter(viewMode: .sourceAccurate)
            let rewritten = rewriter.visit(source.tree)
            guard rewriter.changed else { return .unchanged }
            return .edits([.rewrite(path: source.path, contents: rewritten.description)])
        }
    )
}

/// Each `Cardinal(0)` and `Cardinal(1)` as `Cardinal.zero` and `Cardinal.one`, the type spelled as the call spelled it:
/// the type stays written, so what the expression's type is inferred to be does not change.
internal final class CardinalConstructorRewriter: SyntaxRewriter {
    var changed: Swift::Bool = false

    override func visit(_ node: FunctionCallExprSyntax) -> ExprSyntax {
        let visited = super.visit(node)
        guard let call = visited.as(FunctionCallExprSyntax.self),
            let accessor = CardinalConstructorVisitor.accessor(of: call)
        else { return visited }
        var type = call.calledExpression
        if let member = type.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "init",
            let base = member.base
        {
            type = base
        }
        changed = true
        return ExprSyntax(
            MemberAccessExprSyntax(base: type.trimmed, name: .identifier(accessor))
                .with(\.leadingTrivia, call.leadingTrivia)
                .with(\.trailingTrivia, call.trailingTrivia)
        )
    }
}

@usableFromInline
internal let cardinalZeroOneConstructorMessage: Swift::String =
    "[zero or one literal] [INFRA-101]: `Cardinal(0)` / `Cardinal(1)` "
    + "constructor calls with literal `0` or `1` bypass the typed-system literal "
    + "discipline. Use the canonical accessors `.zero` / `.one` instead. If this site "
    + "is the typed-system bottom-out, escalate to supervisor and apply "
    + "`// swift-linter:disable:next zero or one literal` with a "
    + "`// REASON: <citation>` continuation."

internal final class CardinalConstructorVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    var matches: [Diagnostic.Record] = []

    init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
        self.source = source
        self.severity = severity
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    /// `zero` or `one` for a call `Cardinal(0)` or `Cardinal(1)`; `nil` for any other call.
    static func accessor(of node: FunctionCallExprSyntax) -> Swift::String? {
        guard calleeTypeName(node.calledExpression) == "Cardinal", node.trailingClosure == nil,
            node.arguments.count == 1, let argument = node.arguments.first, argument.label == nil,
            let literal = argument.expression.as(IntegerLiteralExprSyntax.self)
        else { return nil }
        switch literal.literal.text {
        case "0": return "zero"
        case "1": return "one"
        default: return nil
        }
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard Self.accessor(of: node) != nil else { return .visitChildren }
        guard let token = node.calledExpression.firstToken(viewMode: .sourceAccurate) else {
            return .visitChildren
        }
        let location = converter.location(for: token.positionAfterSkippingLeadingTrivia)
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "zero or one literal",
                message: cardinalZeroOneConstructorMessage
            )
        )
        return .visitChildren
    }

    static func calleeTypeName(_ expr: ExprSyntax) -> Swift::String? {
        if let ref = expr.as(DeclReferenceExprSyntax.self) {
            return ref.baseName.text
        }
        if let generic = expr.as(GenericSpecializationExprSyntax.self) {
            return calleeTypeName(generic.expression)
        }
        if let member = expr.as(MemberAccessExprSyntax.self) {
            if member.declName.baseName.text == "init", let base = member.base {
                return calleeTypeName(base)
            }
            return member.declName.baseName.text
        }
        return nil
    }
}
