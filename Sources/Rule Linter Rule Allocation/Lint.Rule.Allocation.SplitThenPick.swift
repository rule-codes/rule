public import Lint
public import Rule_Model
internal import SwiftSyntax

extension Lint.Rule {
    public static let `split then pick` = Lint.Rule.`split then pick`(in: nil)

    public static func `split then pick`(
        in repository: Rule_Model::Rule.Repository.Coordinate?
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
            visitor: { AllocationSplitThenPickVisitor(source: $0, severity: $1, converter: $2) }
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

internal final class AllocationSplitThenPickVisitor: AllocationVisitor {
    init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
        super.init(
            source: source,
            severity: severity,
            converter: converter,
            identifier: "split then pick",
            message: allocationSplitThenPickMessage
        )
    }

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        guard allocationPicks.contains(node.declName.baseName.text),
            let (_, split) = allocationCall(node.base, named: allocationSplits)
        else { return .visitChildren }
        record(at: split.declName.baseName.positionAfterSkippingLeadingTrivia)
        return .visitChildren
    }

    override func visit(_ node: SubscriptCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard node.arguments.count == 1, node.arguments.first?.label == nil,
            let (_, split) = allocationCall(node.calledExpression, named: allocationSplits)
        else { return .visitChildren }
        record(at: split.declName.baseName.positionAfterSkippingLeadingTrivia)
        return .visitChildren
    }
}
