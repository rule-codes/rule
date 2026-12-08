internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.SQL.Registry {
    final class Visitor: SyntaxVisitor {
        var sites: [Syntax] = []

        init() {
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: MacroExpansionExprSyntax) -> SyntaxVisitorContinueKind {
            if node.macroName.text == "sql" { sites.append(Syntax(node)) }
            return .visitChildren
        }

        override func visit(_ node: MacroExpansionDeclSyntax) -> SyntaxVisitorContinueKind {
            if node.macroName.text == "sql" { sites.append(Syntax(node)) }
            return .visitChildren
        }
    }
}
