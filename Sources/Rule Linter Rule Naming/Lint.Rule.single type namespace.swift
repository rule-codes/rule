public import Lint
internal import Lint_Rule_Scope
internal import Rule_Definitions
internal import SwiftSyntax

extension Lint.Rule {
    public static let `single type namespace` = Lint.Rule(.`single type namespace`) { source in
        if source.file.name.id.split(separator: "/", omittingEmptySubsequences: true).dropLast().contains("Tests") {
            return []
        }
        return Lint.Syntax.collect(EnumDeclSyntax.self, in: source.tree, where: namingIsSingleTypeNamespace)
            .map { Lint.Rule.Site($0.name) }
    }
}

private func namingIsSingleTypeNamespace(_ node: EnumDeclSyntax) -> Swift::Bool {
    var typeCount = 0
    for member in node.memberBlock.members {
        let decl = member.decl
        if decl.is(EnumCaseDeclSyntax.self) { return false }
        if decl.is(StructDeclSyntax.self) || decl.is(ClassDeclSyntax.self) || decl.is(EnumDeclSyntax.self)
            || decl.is(ActorDeclSyntax.self) || decl.is(ProtocolDeclSyntax.self)
        {
            typeCount += 1
        } else if !decl.is(TypeAliasDeclSyntax.self) {
            return false
        }
    }
    return typeCount == 1
}
