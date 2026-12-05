public import Lint
public import Rule_Model
internal import SwiftSyntax

extension Lint.Rule {
    public static let `array of literal count` = Lint.Rule.`array of literal count`(in: nil)

    public static func `array of literal count`(
        in repository: Rule_Model::Rule.Repository.Coordinate?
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
            visitor: { AllocationLiteralCountArrayVisitor(source: $0, severity: $1, converter: $2) }
        )
    }
}

@usableFromInline
internal let allocationLiteralCountArrayMessage: Swift::String =
    "[array of literal count] [rule-codes/Issues#106]: an array of a size known when the code is written "
    + "is an allocation each time it is made. Use an `InlineArray` of that size; a constant table becomes "
    + "a static value."

internal final class AllocationLiteralCountArrayVisitor: AllocationVisitor {
    init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
        super.init(
            source: source,
            severity: severity,
            converter: converter,
            identifier: "array of literal count",
            message: allocationLiteralCountArrayMessage
        )
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard allocationNamesArrayType(node.calledExpression),
            node.arguments.count == 2,
            node.arguments.first?.label?.text == "repeating",
            let count = node.arguments.last, count.label?.text == "count",
            count.expression.is(IntegerLiteralExprSyntax.self)
        else { return .visitChildren }
        record(at: node.positionAfterSkippingLeadingTrivia)
        return .visitChildren
    }
}
