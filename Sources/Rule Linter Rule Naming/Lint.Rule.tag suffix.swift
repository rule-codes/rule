#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `tag suffix` = Lint.Rule(.`tag suffix`) { source in
            namingTagSites(in: source.tree)
        }
    }

    internal func namingTagSites(in tree: SourceFileSyntax) -> [Lint.Rule.Site] {
        var matches: [Lint.Rule.Site] = []
        Lint.Syntax.walk(in: tree) { node in
            let name: TokenSyntax? =
                if let decl = node.as(StructDeclSyntax.self), !namingHasStoredInstanceProperty(decl.memberBlock) {
                    decl.name
                } else if let decl = node.as(EnumDeclSyntax.self), !namingHasEnumCase(decl.memberBlock) {
                    decl.name
                } else {
                    nil
                }
            if let name, name.text.hasSuffix("Tag"), name.text != "Tag" {
                matches.append(Lint.Rule.Site(name))
            }
            return .visitChildren
        }
        return matches
    }
#endif
