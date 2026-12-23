#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `hoisted error in public throws` = Lint.Rule(.`hoisted error in public throws`) { source in
            Lint.Syntax.collect(ThrowsClauseSyntax.self, in: source.tree)
                .compactMap(hoistedErrorType)
                .map { Lint.Rule.Site($0) }
        }
    }

    private func hoistedLeafIdentifier(of type: TypeSyntax) -> Swift::String? {
        if let identifier = type.as(IdentifierTypeSyntax.self) { return identifier.name.text }
        if let member = type.as(MemberTypeSyntax.self) { return member.name.text }
        return nil
    }

    private func isPublicDeclarationThrows(_ clause: ThrowsClauseSyntax) -> Bool {
        var node: Syntax? = clause.parent
        while let current = node {
            if current.is(DoStmtSyntax.self) || current.is(ClosureExprSyntax.self)
                || current.is(CodeBlockSyntax.self)
            {
                return false
            }
            let modifiers: DeclModifierListSyntax?
            if let decl = current.as(FunctionDeclSyntax.self) {
                modifiers = decl.modifiers
            } else if let decl = current.as(InitializerDeclSyntax.self) {
                modifiers = decl.modifiers
            } else if let decl = current.as(SubscriptDeclSyntax.self) {
                modifiers = decl.modifiers
            } else if let decl = current.as(VariableDeclSyntax.self) {
                modifiers = decl.modifiers
            } else {
                node = current.parent
                continue
            }
            let names = modifiers.map { $0.map(\.name.tokenKind) } ?? []
            if names.contains(.keyword(.public)) || names.contains(.keyword(.open)) { return true }
            let restricted: [TokenKind] = [
                .keyword(.internal), .keyword(.package), .keyword(.fileprivate), .keyword(.private),
            ]
            if names.contains(where: restricted.contains) { return false }
            var outer = current.parent
            while let enclosing = outer {
                if let ext = enclosing.as(ExtensionDeclSyntax.self) {
                    return ext.modifiers.contains { $0.name.tokenKind == .keyword(.public) }
                }
                outer = enclosing.parent
            }
            return false
        }
        return false
    }

    private func hoistedErrorType(_ clause: ThrowsClauseSyntax) -> TypeSyntax? {
        guard let type = clause.type, isPublicDeclarationThrows(clause) else { return nil }
        guard let leaf = hoistedLeafIdentifier(of: type), leaf.hasPrefix("__") else { return nil }
        return type
    }
#endif
