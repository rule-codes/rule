#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal func throwsPhantomFileGenerics(
        in tree: some SyntaxProtocol
    ) -> [Swift::String: [Swift::String]] {
        var generics: [Swift::String: [Swift::String]] = [:]
        for node in Lint.Syntax.collect(Syntax.self, in: tree) {
            guard let type = Lint.Scope.Declaration.nominal(node) else { continue }
            let parameters = throwsPhantomGenericParameterNames(type.genericParameterClause)
            if !parameters.isEmpty { generics[type.name.text] = parameters }
        }
        return generics
    }
#endif
