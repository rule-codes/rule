#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `property named flags` = Lint.Rule(.`property named flags`) { source in
            Lint.Syntax.collect(
                StructDeclSyntax.self,
                in: source.tree,
                where: { node in
                    guard node.name.text.hasSuffix("Flags"), let inheritance = node.inheritanceClause else {
                        return false
                    }
                    return namingOptionsConformsToOptionSet(inheritance)
                }
            )
            .map { Lint.Rule.Site($0.name) }
        }
    }

    private func namingOptionsConformsToOptionSet(_ clause: InheritanceClauseSyntax) -> Swift::Bool {
        for entry in clause.inheritedTypes {
            if let identifier = entry.type.as(IdentifierTypeSyntax.self),
                identifier.name.text == "OptionSet"
            {
                return true
            }
            if let member = entry.type.as(MemberTypeSyntax.self),
                member.name.text == "OptionSet",
                let base = member.baseType.as(IdentifierTypeSyntax.self),
                base.name.text == "Swift"
            {
                return true
            }
        }
        return false
    }
#endif
