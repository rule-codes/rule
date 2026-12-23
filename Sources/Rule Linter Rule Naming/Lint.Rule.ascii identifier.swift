#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `ascii identifier` = Lint.Rule(.`ascii identifier`) { source in
            let path = source.file.name.id
            guard path.hasPrefix("Sources/") || path.contains("/Sources/") else {
                return []
            }
            return Lint.Syntax.collect(TokenSyntax.self, in: source.tree, where: namingASCIIIdentifierDeclares)
                .map { Lint.Rule.Site($0) }
        }
    }

    private func namingASCIIIdentifierDeclares(_ token: TokenSyntax) -> Swift::Bool {
        guard case .identifier = token.tokenKind,
            !token.text.utf8.allSatisfy({ $0 < 0x80 }),
            let parent = token.parent
        else { return false }
        return if let named = parent.asProtocol((any NamedDeclSyntax).self) {
            named.name.id == token.id
        } else if let pattern = parent.as(IdentifierPatternSyntax.self) {
            pattern.identifier.id == token.id
        } else if let parameter = parent.as(FunctionParameterSyntax.self) {
            parameter.firstName.id == token.id || parameter.secondName?.id == token.id
        } else if let element = parent.as(EnumCaseElementSyntax.self) {
            element.name.id == token.id
        } else {
            false
        }
    }
#endif
