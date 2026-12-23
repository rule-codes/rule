#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `test support sql` = Lint.Rule(.`test support sql`) { source in
            TestSupportSQLVisitor.found(in: source.tree).map { Site($0.node, found: "`\($0.text)` is SQL of this target.") }
        }
    }

    private enum TestSupportSQLVisitor {
    }

    extension TestSupportSQLVisitor {
        static func found(in tree: some SyntaxProtocol) -> [(node: Syntax, text: Swift::String)] {
            var found: [(node: Syntax, text: Swift::String)] = []
            Lint.Syntax.walk(in: tree) { node in
                if node.as(MacroExpansionExprSyntax.self)?.macroName.text == "sql" {
                    found.append((node, "#sql"))
                } else if node.as(FunctionCallExprSyntax.self)?.calledExpression.as(MemberAccessExprSyntax.self)?
                    .declName.baseName.text == "execute"
                {
                    found.append((node, "execute"))
                }
                return .visitChildren
            }
            return found
        }
    }
#endif
