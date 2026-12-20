public import Lint
internal import Linter_Rule_Scope
public import Rule
internal import SwiftSyntax

extension Lint.Rule {
    public static let `array of literal count` = Lint.Rule.`array of literal count`(in: nil)

    public static func `array of literal count`(
        in repository: Rule::Rule.Repository.Coordinate?
    ) -> Lint.Rule {
        .allocation(
            id: "array of literal count",
            in: repository,
            controls: { root in
                [
                    .init(
                        id: "array of literal count bracket",
                        source: "func f() -> UInt32 { var w = [UInt32](repeating: 0, count: 80); w[0] = 1; return w[0] }",
                        path: "\(root)/Sources/Kernel/Schedule.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "array of literal count named",
                        source: "let table = Array(repeating: UInt8(0xFF), count: 256)",
                        path: "\(root)/Sources/Kernel/Table.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "array of literal count variable",
                        source: "func f(_ n: Int) -> [Int] { [Int](repeating: 0, count: n) }",
                        path: "\(root)/Sources/Kernel/Buffer.swift",
                        expectation: .clean
                    ),
                ]
            },
            message: allocationLiteralCountArrayMessage,
            positions: allocationLiteralCountArrays
        )
    }
}

@usableFromInline
internal let allocationLiteralCountArrayMessage: Swift::String =
    "[array of literal count] [rule-codes/Issues#106]: an array of a size known when the code is written "
    + "is an allocation each time it is made. Use an `InlineArray` of that size; a constant table becomes "
    + "a static value."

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
