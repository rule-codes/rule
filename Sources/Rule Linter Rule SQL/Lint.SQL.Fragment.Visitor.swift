internal import Lint
internal import Linter_Rule_Scope
package import SwiftSyntax

extension Lint.SQL.Fragment {
    package final class Visitor: SyntaxVisitor {
        var sites: [Site] = []

        package init() {
            super.init(viewMode: .sourceAccurate)
        }

        package override func visit(_ node: MacroExpansionExprSyntax) -> SyntaxVisitorContinueKind {
            record(Syntax(node), name: node.macroName.text, arguments: node.arguments)
            return .visitChildren
        }

        package override func visit(_ node: MacroExpansionDeclSyntax) -> SyntaxVisitorContinueKind {
            record(Syntax(node), name: node.macroName.text, arguments: node.arguments)
            return .visitChildren
        }

        func record(_ macro: Syntax, name: Swift::String, arguments: LabeledExprListSyntax) {
            guard name == "sql", let first = arguments.first, first.label == nil,
                let literal = first.expression.as(StringLiteralExprSyntax.self)
            else { return }
            sites.append(Site(macro: macro, literal: literal))
        }
    }
}
