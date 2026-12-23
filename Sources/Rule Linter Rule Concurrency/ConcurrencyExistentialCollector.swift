#if Command
    import Lint
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal func concurrencyExistentialProtocols(in root: some SyntaxProtocol) -> [Swift::String] {
        Lint.Syntax.collect(
            SomeOrAnyTypeSyntax.self,
            in: root,
            where: { $0.someOrAnySpecifier.text == "any" }
        ).compactMap { concurrencyLeafName($0.constraint) }
    }
#endif
