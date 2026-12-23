#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Lint.SQL.Fragment {
        enum Visitor {
            static func sites(in tree: some SyntaxProtocol) -> [Site] {
                var sites: [Site] = []
                Lint.Syntax.walk(in: tree) { node in
                    if let macro = node.as(MacroExpansionExprSyntax.self) {
                        sites += site(node, name: macro.macroName.text, arguments: macro.arguments)
                    } else if let macro = node.as(MacroExpansionDeclSyntax.self) {
                        sites += site(node, name: macro.macroName.text, arguments: macro.arguments)
                    }
                    return .visitChildren
                }
                return sites
            }

            static func site(_ macro: Syntax, name: Swift::String, arguments: LabeledExprListSyntax) -> [Site] {
                guard name == "sql", let first = arguments.first, first.label == nil,
                    let literal = first.expression.as(StringLiteralExprSyntax.self)
                else { return [] }
                return [Site(macro: macro, literal: literal)]
            }
        }
    }
#endif
