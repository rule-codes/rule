public import Lint
internal import Linter_Rule_Scope
public import Rule
internal import SwiftSyntax

extension Lint.Rule {
    public static let `transform then join` = Lint.Rule.`transform then join`(in: nil)

    public static func `transform then join`(
        in repository: Rule::Rule.Repository.Coordinate?
    ) -> Lint.Rule {
        .allocation(
            id: "transform then join",
            in: repository,
            controls: { root in
                [
                    .init(
                        id: "transform then join description",
                        source: "func f(_ xs: [Int]) -> String { xs.map { $0.description }.joined(separator: \", \") }",
                        path: "\(root)/Sources/Kernel/List.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "transform then join plain",
                        source: "func f(_ xs: [String]) -> String { xs.joined(separator: \", \") }",
                        path: "\(root)/Sources/Kernel/Joined.swift",
                        expectation: .clean
                    ),
                ]
            },
            message: allocationTransformThenJoinMessage,
            positions: allocationTransformThenJoins
        )
    }
}

@usableFromInline
internal let allocationTransformThenJoinMessage: Swift::String =
    "[transform then join] [rule-codes/Issues#106]: the transform builds an array of values only to "
    + "join them into one, and each value and the array are allocations. This is a sign of a design: a "
    + "serializer that returns a new value. Writing into an output the caller owns has neither."

private let allocationJoinedTransforms: Swift::Set<Swift::String> = ["map", "compactMap", "flatMap"]

private func allocationTransformThenJoins(_ tree: SourceFileSyntax) -> [AbsolutePosition] {
    Lint.Syntax.collect(MemberAccessExprSyntax.self, in: tree).compactMap { node in
        guard node.declName.baseName.text == "joined",
            node.parent?.is(FunctionCallExprSyntax.self) == true,
            let (call, transform) = allocationCall(node.base, named: allocationJoinedTransforms),
            allocationPassesTransform(call)
        else { return nil }
        return transform.declName.baseName.positionAfterSkippingLeadingTrivia
    }
}
