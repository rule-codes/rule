#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `detached task` = Lint.Rule(.`detached task`, suppression: .next) { source in
            guard concurrencyIsSourceFile(source.file.name.id) else { return [] }
            let detached = Lint.Syntax.collect(
                MemberAccessExprSyntax.self,
                in: source.tree,
                where: { node in
                    guard node.declName.baseName.text == "detached", let base = node.base else { return false }
                    return concurrencyIsTaskType(base)
                }
            )
            return detached.map { Lint.Rule.Site($0) }
        }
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
