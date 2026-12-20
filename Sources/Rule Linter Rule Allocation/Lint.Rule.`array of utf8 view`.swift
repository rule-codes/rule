public import Lint
internal import Linter_Rule_Scope
public import Rule
internal import SwiftSyntax

extension Lint.Rule {
    public static let `array of utf8 view` = Lint.Rule.`array of utf8 view`(in: nil)

    public static func `array of utf8 view`(
        in repository: Rule::Rule.Repository.Coordinate?
    ) -> Lint.Rule {
        .allocation(
            id: "array of utf8 view",
            in: repository,
            controls: { root in
                [
                    .init(
                        id: "array of utf8 view named",
                        source: "func f(_ text: String) -> Int { Array(text.utf8).count }",
                        path: "\(root)/Sources/Kernel/Copy.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "array of utf8 view bracket",
                        source: "func f(_ text: String) -> [UInt8] { [UInt8](text.utf8) }",
                        path: "\(root)/Sources/Kernel/Bytes.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "array of utf8 view iterated",
                        source: "func f(_ text: String) -> Int { var n = 0; for b in text.utf8 { n &+= Int(b) }; return n }",
                        path: "\(root)/Sources/Kernel/Sum.swift",
                        expectation: .clean
                    ),
                ]
            },
            message: allocationUTF8CopyMessage,
            positions: allocationUTF8Copies
        )
    }
}

@usableFromInline
internal let allocationUTF8CopyMessage: Swift::String =
    "[array of utf8 view] [rule-codes/Issues#106]: copying a string's UTF-8 view into an array is an "
    + "allocation. Iterate `utf8` itself, or read its `span`."

private func allocationUTF8Copies(_ tree: SourceFileSyntax) -> [AbsolutePosition] {
    Lint.Syntax.collect(
        FunctionCallExprSyntax.self,
        in: tree,
        where: { node in
            guard allocationNamesArrayType(node.calledExpression),
                node.arguments.count == 1,
                let argument = node.arguments.first, argument.label == nil
            else { return false }
            return argument.expression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "utf8"
        }
    ).map(\.positionAfterSkippingLeadingTrivia)
}
