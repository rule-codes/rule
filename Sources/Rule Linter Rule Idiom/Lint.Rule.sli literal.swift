#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `sli literal` = Lint.Rule(.`sli literal`) { source in
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: source.tree, where: idiomSliLiteral).map { Lint.Rule.Site($0) }
        }
    }

    internal func idiomSliOuterCalleeName(_ call: FunctionCallExprSyntax) -> Swift::String? {
        let callee = call.calledExpression
        if let reference = callee.as(DeclReferenceExprSyntax.self) {
            return reference.baseName.text
        }
        if let specialization = callee.as(GenericSpecializationExprSyntax.self),
            let reference = specialization.expression.as(DeclReferenceExprSyntax.self)
        {
            return reference.baseName.text
        }
        return nil
    }

    internal func idiomSliBareCalleeName(_ call: FunctionCallExprSyntax) -> Swift::String? {
        call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text
    }

    internal func idiomSliSingleUnlabeledArgument(_ call: FunctionCallExprSyntax) -> ExprSyntax? {
        guard call.trailingClosure == nil,
            call.additionalTrailingClosures.isEmpty,
            call.arguments.count == 1,
            let only = call.arguments.first,
            only.label == nil
        else { return nil }
        return only.expression
    }

    private func idiomSliLiteral(_ node: FunctionCallExprSyntax) -> Swift::Bool {
        guard let outerName = idiomSliOuterCalleeName(node),
            outerName == "Index" || outerName == "Tagged",
            let ordinalArgument = idiomSliSingleUnlabeledArgument(node),
            let ordinalCall = ordinalArgument.as(FunctionCallExprSyntax.self),
            idiomSliBareCalleeName(ordinalCall) == "Ordinal",
            let uintArgument = idiomSliSingleUnlabeledArgument(ordinalCall),
            let uintCall = uintArgument.as(FunctionCallExprSyntax.self),
            idiomSliBareCalleeName(uintCall) == "UInt",
            let innerArgument = idiomSliSingleUnlabeledArgument(uintCall)
        else { return false }
        return innerArgument.is(IntegerLiteralExprSyntax.self)
    }
#endif
