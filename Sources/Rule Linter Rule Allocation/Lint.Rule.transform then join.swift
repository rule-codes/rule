#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `transform then join` = Lint.Rule(.`transform then join`, default: .note) { source in
            allocationSites(in: source, at: allocationTransformThenJoins)
        }
    }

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
#endif
