#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Naming.Mirror {
        internal enum Reference {}
    }

    extension Naming.Mirror.Reference {
        internal static func found(_ name: Swift::String, in root: Syntax) -> Swift::Bool {
            Lint.Syntax.contains(
                MemberAccessExprSyntax.self,
                in: root,
                where: { node in
                    guard Naming.Mirror.spelling(node.declName.baseName) == name,
                        let base = node.base?.as(DeclReferenceExprSyntax.self)
                    else { return false }
                    return Naming.Mirror.modules.contains(base.baseName.text)
                }
            )
                || Lint.Syntax.contains(
                    MemberTypeSyntax.self,
                    in: root,
                    where: { node in
                        guard Naming.Mirror.spelling(node.name) == name,
                            let base = node.baseType.as(IdentifierTypeSyntax.self)
                        else { return false }
                        return Naming.Mirror.modules.contains(base.name.text)
                    }
                )
        }
    }
#endif
