#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `try optional` = Lint.Rule(
            .`try optional`,
            suppression: .next
        ) { source in
            Lint.Syntax.collect(TryExprSyntax.self, in: source.tree).compactMap { node in
                guard let mark = node.questionOrExclamationMark,
                    mark.tokenKind == .postfixQuestionMark,
                    !`Try Optional Visitor`.isCleanup(Syntax(node))
                else { return nil }
                return Lint.Rule.Site(mark)
            }
        }
    }

    internal enum `Try Optional Visitor` {
    }

    extension `Try Optional Visitor` {
        static func isCleanup(_ syntax: Syntax) -> Swift::Bool {
            var current = syntax.parent
            while let candidate = current {
                if candidate.is(DeferStmtSyntax.self) { return true }
                if candidate.is(ClosureExprSyntax.self) || candidate.is(FunctionDeclSyntax.self)
                    || candidate.is(InitializerDeclSyntax.self) || candidate.is(AccessorDeclSyntax.self)
                {
                    return false
                }
                current = candidate.parent
            }
            return false
        }
    }
#endif
