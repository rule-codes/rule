public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {

    public static let `for loop in result builder` = Lint.Rule.`for loop in result builder`(
        allowlist: `result builder for loop default allowlist`
    )

    public static func `for loop in result builder`(
        allowlist: Set<Swift::String>
    ) -> Lint.Rule {
        Lint.Rule(
            id: "for loop in result builder",
            default: .warning,
            suppression: .next,
            controls: [
                .init(
                    id: "for loop in result builder array",
                    source: """
                        let values = Array<Int> {
                          for value in 0..<100 {
                            value
                          }
                        }
                        """,
                    path: "Controls/ForLoopInResultBuilder.swift",
                    expectation: .findings(1)
                ),
                .init(
                    id: "for loop in result builder in tests",
                    source: """
                        let values = Array<Int> {
                          for value in 0..<100 {
                            value
                          }
                        }
                        """,
                    path: "Tests/Builder Tests/ForLoop.swift",
                    expectation: .clean
                ),
            ],
            observe: Lint.Rule.measured { source, severity in
                if source.file.name.path.split(separator: "/", omittingEmptySubsequences: true).dropLast().contains("Tests") {
                    return []
                }
                return Lint.Syntax.collect(FunctionCallExprSyntax.self, in: source.tree).flatMap { node in
                    resultBuilderForLoopBraces(in: node, allowlist: allowlist).map { position in
                        source.record(
                            at: position,
                            severity: severity,
                            identifier: "for loop in result builder",
                            message: `result builder for loop message`
                        )
                    }
                }
            }
        )
    }
}

public let `result builder for loop default allowlist`: Set<Swift::String> = [

    "Array",
    "Swift.Array",
    "ContiguousArray",
    "Swift.ContiguousArray",
    "ArraySlice",
    "Swift.ArraySlice",
    "Set",
    "Swift.Set",
    "Dictionary",
    "Swift.Dictionary",

    "Buffer.Linear",
    "Buffer.Ring",
    "List.Linked",
    "Stack",
    "Queue",
    "Queue.Linked",
    "Heap",
    "Set.Ordered",
    "Bitset",
    "Dictionary.Ordered",
    "Tree.Binary",
    "Tree.Unbounded",
    "Tree.N",
]

@usableFromInline
internal let `result builder for loop message`: Swift::String =
    "[for loop in result builder] [PATTERN-063]: "
    + "`for`-loop in result-builder body materializes a fresh [Element] per "
    + "iteration (12-44x slower than imperative under SE-0289). Write the sequence "
    + "directly: `Builder { 0..<N }` instead of `Builder { for i in 0..<N { i } }`. "
    + "If iteration is genuinely required, escalate to "
    + "supervisor and apply "
    + "`// swift-linter:disable:next for loop in result builder` with a "
    + "`// REASON: <citation>` continuation."

internal func resultBuilderForLoopBraces(
    in node: FunctionCallExprSyntax,
    allowlist: Set<Swift::String>
) -> [AbsolutePosition] {
    guard let identifier = ResultBuilderForLoop.callee(of: node.calledExpression), allowlist.contains(identifier) else {
        return []
    }
    var positions: [AbsolutePosition] = []
    if let trailing = node.trailingClosure, ResultBuilderForLoop.hasForLoop(in: trailing.statements) {
        positions.append(trailing.leftBrace.positionAfterSkippingLeadingTrivia)
    }
    for argument in node.arguments {
        if let closure = argument.expression.as(ClosureExprSyntax.self),
            ResultBuilderForLoop.hasForLoop(in: closure.statements)
        {
            positions.append(closure.leftBrace.positionAfterSkippingLeadingTrivia)
        }
    }
    return positions
}

internal enum ResultBuilderForLoop {
}

extension ResultBuilderForLoop {
    static func hasForLoop(in statements: CodeBlockItemListSyntax) -> Bool {
        Lint.Syntax.contains(ForStmtSyntax.self, in: statements, skipping: { $0.is(ClosureExprSyntax.self) })
    }

    static func callee(of expression: ExprSyntax) -> Swift::String? {
        if let memberAccess = expression.as(MemberAccessExprSyntax.self) {
            guard let base = memberAccess.base else {
                return nil
            }
            guard let baseIdentifier = callee(of: base) else {
                return nil
            }
            return baseIdentifier + "." + memberAccess.declName.baseName.text
        }
        if let genericSpec = expression.as(GenericSpecializationExprSyntax.self) {
            return callee(of: genericSpec.expression)
        }
        if let declRef = expression.as(DeclReferenceExprSyntax.self) {
            return declRef.baseName.text
        }
        return nil
    }
}
