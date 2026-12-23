#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum PlatformNamespace {}

    extension PlatformNamespace {
        internal static func sites(in tree: SourceFileSyntax) -> [Lint.Rule.Site] {
            var sites: [Lint.Rule.Site] = []
            Lint.Syntax.walk(in: tree) { node in
                if let found = root(node) {
                    sites.append(Lint.Rule.Site(found.node, case: "outside platform code", ["name": found.name]))
                }
                return .visitChildren
            }
            return sites
        }

        private static func root(_ node: Syntax) -> (name: Swift::String, node: Syntax)? {
            if let node = node.as(MemberAccessExprSyntax.self), node.declName.baseName.text == "Kernel",
                let base = node.base?.as(DeclReferenceExprSyntax.self),
                platformNamespaceRoots.contains(base.baseName.text)
            {
                return (base.baseName.text, Syntax(base))
            }
            if let node = node.as(MemberTypeSyntax.self), node.name.text == "Kernel",
                let base = node.baseType.as(IdentifierTypeSyntax.self),
                platformNamespaceRoots.contains(base.name.text)
            {
                return (base.name.text, Syntax(base))
            }
            return nil
        }
    }
#endif
