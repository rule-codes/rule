public import Lint
internal import Linter_Rule_Scope
public import Rule
internal import SwiftSyntax

extension Lint.Rule {
    public static let `split then pick` = Lint.Rule.`split then pick`(in: nil)

    public static func `split then pick`(
        in repository: Rule::Rule.Repository.Coordinate?
    ) -> Lint.Rule {
        .allocation(
            id: "split then pick",
            in: repository,
            controls: { root in
                [
                    .init(
                        id: "split then pick first",
                        source: "func f(_ s: Substring) -> Substring? { s.split(separator: \":\").first }",
                        path: "\(root)/Sources/Kernel/Head.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "split then pick subscript",
                        source: "func f(_ s: Substring) -> Substring { s.split(separator: \".\")[1] }",
                        path: "\(root)/Sources/Kernel/Second.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "split then pick count",
                        source: "func f(_ s: Substring) -> Int { s.split(separator: \" \").count }",
                        path: "\(root)/Sources/Kernel/Words.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "split then pick kept",
                        source: "func f(_ s: Substring) -> [Substring] { s.split(separator: \" \") }",
                        path: "\(root)/Sources/Kernel/Parts.swift",
                        expectation: .clean
                    ),
                ]
            },
            message: allocationSplitThenPickMessage,
            positions: allocationSplitThenPicks
        )
    }
}

@usableFromInline
internal let allocationSplitThenPickMessage: Swift::String =
    "[split then pick] [rule-codes/Issues#106]: splitting builds an array of every part to read one part "
    + "or their number. Find the separator with `firstIndex(of:)` or `lastIndex(of:)`, or count it with "
    + "`count(where:)`."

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
