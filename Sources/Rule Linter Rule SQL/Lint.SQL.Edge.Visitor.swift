internal import Lint
internal import Linter_Rule_Scope
package import SwiftSyntax

extension Lint.SQL.Edge {
    package final class Visitor: SyntaxVisitor {
        var calls: [MemberAccessExprSyntax] = []
        var built: [MemberAccessExprSyntax] = []
        var executions: [MemberAccessExprSyntax] = []

        package init() {
            super.init(viewMode: .sourceAccurate)
        }

        package override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            if let member = Lint.SQL.Edge.execution(of: node) {
                executions.append(member)
                if !Lint.SQL.Edge.isEdge(Syntax(node)) {
                    calls.append(member)
                } else if Lint.SQL.Edge.isBuilt(member) {
                    built.append(member)
                }
            }
            return .visitChildren
        }
    }
}
