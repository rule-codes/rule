#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `split then pick` = Lint.Rule(.`split then pick`, default: .note) { source in
            allocationSites(in: source, at: allocationSplitThenPicks)
        }
    }

    private let allocationSplits: Swift::Set<Swift::String> = ["split", "components"]
    private let allocationPicks: Swift::Set<Swift::String> = ["first", "last", "count"]

    private func allocationSplitThenPicks(_ tree: SourceFileSyntax) -> [AbsolutePosition] {
        var positions: [AbsolutePosition] = []
        Lint.Syntax.walk(in: tree) { node in
            if let access = node.as(MemberAccessExprSyntax.self),
                allocationPicks.contains(access.declName.baseName.text),
                let (_, split) = allocationCall(access.base, named: allocationSplits)
            {
                positions.append(split.declName.baseName.positionAfterSkippingLeadingTrivia)
            } else if let subscripted = node.as(SubscriptCallExprSyntax.self),
                subscripted.arguments.count == 1, subscripted.arguments.first?.label == nil,
                let (_, split) = allocationCall(subscripted.calledExpression, named: allocationSplits)
            {
                positions.append(split.declName.baseName.positionAfterSkippingLeadingTrivia)
            }
            return .visitChildren
        }
        return positions
    }
#endif
