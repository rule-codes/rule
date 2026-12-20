internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

internal func throwsPhantomFileGenerics(
    in tree: some SyntaxProtocol
) -> [Swift::String: [Swift::String]] {
    var generics: [Swift::String: [Swift::String]] = [:]
    for node in Lint.Syntax.collect(Syntax.self, in: tree) {
        guard
            node.is(StructDeclSyntax.self) || node.is(EnumDeclSyntax.self)
                || node.is(ClassDeclSyntax.self) || node.is(ActorDeclSyntax.self),
            let name = node.asProtocol((any NamedDeclSyntax).self)?.name.text
        else { continue }
        let clause = node.asProtocol((any WithGenericParametersSyntax).self)?.genericParameterClause
        let parameters = throwsPhantomGenericParameterNames(clause)
        if !parameters.isEmpty { generics[name] = parameters }
    }
    return generics
}
