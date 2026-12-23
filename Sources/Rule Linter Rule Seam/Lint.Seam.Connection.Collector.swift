#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Lint.Seam.Connection {

        internal enum Collector {
            static func found(in type: some SyntaxProtocol) -> Swift::Bool {
                Lint.Syntax.contains(
                    MemberTypeSyntax.self,
                    in: type,
                    where: { node in
                        ["SQLite", "ISO.9075"].contains(node.baseType.trimmedDescription)
                            && ["Database", "Connection"].contains(node.name.text)
                    }
                )
            }
        }
    }
#endif
