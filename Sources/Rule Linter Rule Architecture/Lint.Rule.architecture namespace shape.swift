#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `architecture namespace shape` = Lint.Rule(.`architecture namespace shape`) { source in
            Lint.Syntax.collect(
                EnumDeclSyntax.self,
                in: source.tree,
                where: { node in
                    node.inheritanceClause == nil
                        && !node.memberBlock.members.contains { $0.decl.is(EnumCaseDeclSyntax.self) }
                }
            )
            .flatMap { node in
                node.memberBlock.members.compactMap { member in
                    architectureNamespaceShapeInstanceMember(member.decl).map { Lint.Rule.Site($0) }
                }
            }
        }
    }

    private func architectureNamespaceShapeInstanceMember(
        _ declaration: DeclSyntax
    ) -> Syntax? {
        if let function = declaration.as(FunctionDeclSyntax.self) {
            return architectureNamespaceShapeIsTypeMember(function.modifiers)
                ? nil : Syntax(function)
        }
        if let variable = declaration.as(VariableDeclSyntax.self) {
            return architectureNamespaceShapeIsTypeMember(variable.modifiers)
                ? nil : Syntax(variable)
        }
        if let subscriptDeclaration = declaration.as(SubscriptDeclSyntax.self) {
            return architectureNamespaceShapeIsTypeMember(subscriptDeclaration.modifiers)
                ? nil : Syntax(subscriptDeclaration)
        }
        if let initializer = declaration.as(InitializerDeclSyntax.self) {
            return Syntax(initializer)
        }
        return nil
    }

    private func architectureNamespaceShapeIsTypeMember(
        _ modifiers: DeclModifierListSyntax
    ) -> Swift::Bool {
        modifiers.contains { modifier in
            modifier.name.tokenKind == .keyword(.static) || modifier.name.tokenKind == .keyword(.class)
        }
    }
#endif
