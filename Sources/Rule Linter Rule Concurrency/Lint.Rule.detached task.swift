#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `detached task` = Lint.Rule(.`detached task`, suppression: .next) { source in
            guard concurrencyIsSourceFile(source.address) else { return [] }
            let detached = Lint.Syntax.collect(
                MemberAccessExprSyntax.self,
                in: source.tree,
                where: { node in
                    guard node.declName.baseName.text == "detached", let base = node.base else { return false }
                    return concurrencyIsTaskType(base) && !concurrencyIsAwaitedYield(node)
                }
            )
            return detached.map { Lint.Rule.Site($0) }
        }
    }

    internal func concurrencyIsAwaitedYield(_ detached: MemberAccessExprSyntax) -> Swift::Bool {
        guard let call = detached.parent?.as(FunctionCallExprSyntax.self), call.additionalTrailingClosures.isEmpty,
            let value = call.parent?.as(MemberAccessExprSyntax.self), value.declName.baseName.text == "value",
            let body = call.trailingClosure ?? call.arguments.last?.expression.as(ClosureExprSyntax.self),
            body.statements.count == 1,
            let wait = body.statements.first?.item.as(AwaitExprSyntax.self),
            let yield = wait.expression.as(FunctionCallExprSyntax.self), yield.arguments.isEmpty, yield.trailingClosure == nil,
            let name = yield.calledExpression.as(MemberAccessExprSyntax.self), name.declName.baseName.text == "yield",
            let base = name.base
        else { return false }
        return concurrencyIsTaskType(base)
    }

    internal func concurrencyIsTaskType(_ expression: ExprSyntax) -> Swift::Bool {
        if let reference = expression.as(DeclReferenceExprSyntax.self) { return reference.baseName.text == "Task" }
        if let generic = expression.as(GenericSpecializationExprSyntax.self) { return concurrencyIsTaskType(generic.expression) }
        if let member = expression.as(MemberAccessExprSyntax.self) {
            return member.declName.baseName.text == "Task" && member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == "Swift"
        }
        return false
    }
#endif
