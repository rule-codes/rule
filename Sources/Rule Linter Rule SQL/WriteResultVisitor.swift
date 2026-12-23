#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `write result` = Lint.Rule(.`write result`) { source in
            WriteResultVisitor.found(in: source.tree)
        }
    }

    private enum WriteResultVisitor {
    }

    extension WriteResultVisitor {
        static func found(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree).flatMap { node in
                guard node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "write",
                    let closure = node.trailingClosure ?? node.arguments.last?.expression.as(ClosureExprSyntax.self)
                else { return [Lint.Rule.Site]() }
                return inner(closure.statements)
            }
        }

        static func inner(_ statements: CodeBlockItemListSyntax) -> [Lint.Rule.Site] {
            var found: [Lint.Rule.Site] = []
            Lint.Syntax.walk(in: statements) { node in
                if node.is(ClosureExprSyntax.self) { return .skipChildren }
                if let statement = node.as(DoStmtSyntax.self), !statement.catchClauses.isEmpty {
                    found.append(Lint.Rule.Site(node, case: "catches"))
                } else if let statement = node.as(ReturnStmtSyntax.self) {
                    let text = statement.expression?.trimmedDescription ?? ""
                    if text.hasPrefix(".success(") || text.hasPrefix(".failure(") || text.hasPrefix("Result")
                        || text.contains("Result<")
                    {
                        found.append(Lint.Rule.Site(node, case: "returns a result"))
                    }
                }
                return .visitChildren
            }
            return found
        }
    }
#endif
