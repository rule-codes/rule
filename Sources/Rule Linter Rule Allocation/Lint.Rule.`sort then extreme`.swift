public import Lint
internal import Linter_Rule_Scope
public import Rule
internal import SwiftSyntax

extension Lint.Rule {
    public static let `sort then extreme` = Lint.Rule.`sort then extreme`(in: nil)

    public static func `sort then extreme`(
        in repository: Rule::Rule.Repository.Coordinate?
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
            message: allocationSortThenExtremeMessage,
            positions: allocationSortThenExtremes
        )
    }
}

@usableFromInline
internal let allocationSortThenExtremeMessage: Swift::String =
    "[sort then extreme] [rule-codes/Issues#106]: sorting builds a new array to read one end of it. "
    + "Use `min()` or `max()`, or `min(by:)` or `max(by:)` with the same order."

private func allocationSortThenExtremes(_ tree: SourceFileSyntax) -> [AbsolutePosition] {
    Lint.Syntax.collect(MemberAccessExprSyntax.self, in: tree).compactMap { node in
        let name = node.declName.baseName.text
        guard name == "first" || name == "last",
            let (call, sort) = allocationCall(node.base, named: ["sorted"]),
            call.arguments.isEmpty || call.arguments.first?.label?.text == "by"
        else { return nil }
        return sort.declName.baseName.positionAfterSkippingLeadingTrivia
    }
}
