#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `array of utf8 view` = Lint.Rule(.`array of utf8 view`, default: .note) { source in
            allocationSites(in: source, at: allocationUTF8Copies)
        }
    }

    private func allocationUTF8Copies(_ tree: SourceFileSyntax) -> [AbsolutePosition] {
        Lint.Syntax.collect(
            FunctionCallExprSyntax.self,
            in: tree,
            where: { node in
                guard allocationNamesArrayType(node.calledExpression),
                    node.arguments.count == 1,
                    let argument = node.arguments.first, argument.label == nil
                else { return false }
                return argument.expression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "utf8"
            }
        ).map(\.positionAfterSkippingLeadingTrivia)
    }
#endif
