public import Lint
public import Rule_Model
internal import SwiftSyntax

extension Lint.Rule {
    public static let `transform then reduce` = Lint.Rule.`transform then reduce`(in: nil)

    public static func `transform then reduce`(
        in repository: Rule_Model::Rule.Repository.Coordinate?
    ) -> Lint.Rule {
        .allocation(
            id: "transform then reduce",
            in: repository,
            controls: { root in
                [
                    .init(
                        id: "transform then reduce filter count",
                        source: "func f(_ xs: [Int]) -> Int { xs.filter { $0 > 1 }.count }",
                        path: "\(root)/Sources/Kernel/Count.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "transform then reduce key path contains",
                        source: "func f(_ xs: [P]) -> Bool { xs.map(\\.id).contains(3) }",
                        path: "\(root)/Sources/Kernel/Contains.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "transform then reduce lazy",
                        source: "func f(_ xs: [Int]) -> Int? { xs.lazy.map { $0 * 2 }.first }",
                        path: "\(root)/Sources/Kernel/Lazy.swift",
                        expectation: .clean
                    ),
                    .init(
                        id: "transform then reduce lazy chain",
                        source: "func f(_ xs: [Int]) -> Int? { xs.lazy.filter { $0 > 1 }.map { $0 * 2 }.first }",
                        path: "\(root)/Sources/Kernel/LazyChain.swift",
                        expectation: .clean
                    ),
                    .init(
                        id: "transform then reduce kept",
                        source: "func f(_ xs: [Int]) -> [Int] { xs.map { $0 * 2 } }",
                        path: "\(root)/Sources/Kernel/Kept.swift",
                        expectation: .clean
                    ),
                ]
            },
            visitor: { AllocationTransformThenReduceVisitor(source: $0, severity: $1, converter: $2) }
        )
    }
}

@usableFromInline
internal let allocationTransformThenReduceMessage: Swift::String =
    "[transform then reduce] [rule-codes/Issues#106]: the transform builds an array that is only reduced "
    + "at once, and the array is an allocation. Use `count(where:)`, `first(where:)`, "
    + "`contains(where:)`, `allSatisfy`, `min(by:)` or `max(by:)` on the source, or put `.lazy` before "
    + "the transform."

private let allocationTransforms: Swift::Set<Swift::String> = ["map", "filter", "compactMap", "flatMap"]
private let allocationReductions: Swift::Set<Swift::String> = [
    "count", "first", "last", "isEmpty", "contains", "reduce", "min", "max", "allSatisfy",
]

internal final class AllocationTransformThenReduceVisitor: AllocationVisitor {
    init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
        super.init(
            source: source,
            severity: severity,
            converter: converter,
            identifier: "transform then reduce",
            message: allocationTransformThenReduceMessage
        )
    }

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        guard allocationReductions.contains(node.declName.baseName.text),
            let (call, transform) = allocationCall(node.base, named: allocationTransforms),
            allocationPassesTransform(call),
            !allocationIsLazy(transform.base)
        else { return .visitChildren }
        record(at: transform.declName.baseName.positionAfterSkippingLeadingTrivia)
        return .visitChildren
    }
}

/// Whether a chain of calls and member accesses passes through `.lazy`: `xs.lazy.filter { }.map { }`.
private func allocationIsLazy(_ expression: ExprSyntax?) -> Swift::Bool {
    var current = expression
    while let node = current {
        if let member = node.as(MemberAccessExprSyntax.self) {
            if member.declName.baseName.text == "lazy" { return true }
            current = member.base
        } else if let call = node.as(FunctionCallExprSyntax.self) {
            current = call.calledExpression
        } else {
            return false
        }
    }
    return false
}
