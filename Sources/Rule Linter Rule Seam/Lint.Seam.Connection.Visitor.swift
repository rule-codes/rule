#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Lint.Seam.Connection {

        internal enum Visitor {
            static func sites(in tree: some SyntaxProtocol) -> [FunctionDeclSyntax] {
                var sites: [FunctionDeclSyntax] = []
                Lint.Syntax.walk(in: tree) { node in
                    guard let function = node.as(FunctionDeclSyntax.self) else { return .visitChildren }
                    if Lint.Seam.Connection.isPublic(function), Lint.Seam.Connection.takesConnection(function),
                        !Lint.Seam.Connection.lifecycle.contains(function.name.text),
                        !Lint.Seam.Connection.isAdapter(function), !Lint.Seam.Connection.isWitness(function)
                    {
                        sites.append(function)
                    }
                    return .skipChildren
                }
                return sites
            }
        }
    }
#endif
