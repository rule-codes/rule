#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    package import SwiftSyntax

    extension Lint.SQL.Edge {
        package struct Visitor {
            var calls: [MemberAccessExprSyntax] = []
            var built: [MemberAccessExprSyntax] = []
            var executions: [MemberAccessExprSyntax] = []

            package init(in tree: some SyntaxProtocol) {
                for node in Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree) {
                    guard let member = Lint.SQL.Edge.execution(of: node) else { continue }
                    executions.append(member)
                    if !Lint.SQL.Edge.isEdge(Syntax(node)) {
                        calls.append(member)
                    } else if Lint.SQL.Edge.isBuilt(member) {
                        built.append(member)
                    }
                }
            }
        }
    }
#endif
