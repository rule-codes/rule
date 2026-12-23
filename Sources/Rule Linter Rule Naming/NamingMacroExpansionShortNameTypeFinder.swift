#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum NamingMacroExpansionShortNameTypeFinder {
    }

    extension NamingMacroExpansionShortNameTypeFinder {
        static func names(in root: some SyntaxProtocol) -> [Swift::String] {
            var matches: [Swift::String] = []
            var genericParameters: Swift::Set<Swift::String> = []
            Lint.Syntax.walk(in: root) { node in
                if let parameter = node.as(GenericParameterSyntax.self) {
                    genericParameters.insert(parameter.name.text)
                } else if let type = node.as(IdentifierTypeSyntax.self), counts(type, genericParameters) {
                    matches.append(type.name.text)
                }
                return .visitChildren
            }
            return matches
        }

        private static func counts(
            _ node: IdentifierTypeSyntax,
            _ genericParameters: Swift::Set<Swift::String>
        ) -> Swift::Bool {
            let name = node.name.text
            if name == "Self" || name == "__macro_interpolation__" { return false }
            if genericParameters.contains(name) { return false }
            if node.moduleSelector != nil { return false }
            if let member = node.parent?.as(MemberTypeSyntax.self), member.baseType.id == node.id {
                return false
            }
            if let attribute = node.parent?.as(AttributeSyntax.self),
                attribute.attributeName.id == node.id,
                name.first?.isUppercase != true
            {
                return false
            }
            return true
        }
    }
#endif
