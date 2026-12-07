import Lint
internal import SwiftSyntax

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
