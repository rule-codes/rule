public import Lint
public import Rule_Model
internal import SwiftSyntax

extension Lint.Rule {
    public static let `sort then extreme` = Lint.Rule.`sort then extreme`(in: nil)

    public static func `sort then extreme`(
        in repository: Rule_Model::Rule.Repository.Coordinate?
    ) -> Lint.Rule {
        .allocation(
            id: "sort then extreme",
            in: repository,
            controls: { root in
                [
                    .init(
                        id: "sort then extreme first",
                        source: "func f(_ xs: [Int]) -> Int? { xs.sorted().first }",
                        path: "\(root)/Sources/Kernel/Least.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "sort then extreme by last",
                        source: "func f(_ xs: [Int]) -> Int? { xs.sorted(by: >).last }",
                        path: "\(root)/Sources/Kernel/Greatest.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "sort then extreme kept",
                        source: "func f(_ xs: [Int]) -> [Int] { xs.sorted() }",
                        path: "\(root)/Sources/Kernel/Sorted.swift",
                        expectation: .clean
                    ),
                ]
            },
            visitor: { AllocationSortThenExtremeVisitor(source: $0, severity: $1, converter: $2) }
        )
    }
}

@usableFromInline
internal let allocationSortThenExtremeMessage: Swift::String =
    "[sort then extreme] [rule-codes/Issues#106]: sorting builds a new array to read one end of it. "
    + "Use `min()` or `max()`, or `min(by:)` or `max(by:)` with the same order."

internal final class AllocationSortThenExtremeVisitor: AllocationVisitor {
    init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
        super.init(
            source: source,
            severity: severity,
            converter: converter,
            identifier: "sort then extreme",
            message: allocationSortThenExtremeMessage
        )
    }

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        let name = node.declName.baseName.text
        guard name == "first" || name == "last",
            let (call, sort) = allocationCall(node.base, named: ["sorted"]),
            call.arguments.isEmpty || call.arguments.first?.label?.text == "by"
        else { return .visitChildren }
        record(at: sort.declName.baseName.positionAfterSkippingLeadingTrivia)
        return .visitChildren
    }
}
