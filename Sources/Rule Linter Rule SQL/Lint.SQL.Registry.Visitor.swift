#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Lint.SQL.Registry {
        enum Visitor {
            static func sites(in tree: some SyntaxProtocol) -> [Syntax] {
                var sites: [Syntax] = []
                Lint.Syntax.walk(in: tree) { node in
                    if node.as(MacroExpansionExprSyntax.self)?.macroName.text == "sql"
                        || node.as(MacroExpansionDeclSyntax.self)?.macroName.text == "sql"
                    {
                        sites.append(node)
                    }
                    return .visitChildren
                }
                return sites
            }
        }
    }
#endif
