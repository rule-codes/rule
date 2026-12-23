#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `array of literal count` = Lint.Rule(.`array of literal count`, default: .note) { source in
            allocationSites(in: source, at: allocationLiteralCountArrays)
        }
    }

    private func allocationLiteralCountArrays(_ tree: SourceFileSyntax) -> [AbsolutePosition] {
        Lint.Syntax.collect(
            FunctionCallExprSyntax.self,
            in: tree,
            where: { node in
                allocationNamesArrayType(node.calledExpression)
                    && node.arguments.count == 2
                    && node.arguments.first?.label?.text == "repeating"
                    && node.arguments.last.map { $0.label?.text == "count" && $0.expression.is(IntegerLiteralExprSyntax.self) } == true
            }
        ).map(\.positionAfterSkippingLeadingTrivia)
    }
#endif
