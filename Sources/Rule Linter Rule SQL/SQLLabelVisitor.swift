#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `sql label` = Lint.Rule(.`sql label`) { source in
            SQLLabelVisitor.labels(in: source.tree).map { Site($0) }
        }
    }

    internal enum SQLLabelVisitor {
    }

    extension SQLLabelVisitor {
        static func labels(in tree: some SyntaxProtocol) -> [TokenSyntax] {
            Lint.Syntax.collect(LabeledExprSyntax.self, in: tree).compactMap { node in
                guard let label = node.label, label.text == "sql",
                    let list = node.parent?.as(LabeledExprListSyntax.self),
                    let owner = list.parent
                else { return nil }
                let called =
                    owner.is(FunctionCallExprSyntax.self)
                    || owner.is(SubscriptCallExprSyntax.self)
                    || owner.is(MacroExpansionExprSyntax.self)
                    || owner.is(MacroExpansionDeclSyntax.self)
                return called ? label : nil
            }
        }
    }
#endif
