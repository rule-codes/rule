#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `transform then reduce` = Lint.Rule(.`transform then reduce`, default: .warning) { source in
            allocationSites(in: source, at: allocationTransformThenReductions)
        }
    }

    private let allocationTransforms: Swift::Set<Swift::String> = ["map", "filter", "compactMap", "flatMap"]
    private let allocationReductions: Swift::Set<Swift::String> = [
        "count", "first", "last", "isEmpty", "contains", "reduce", "min", "max", "allSatisfy",
    ]

    private func allocationTransformThenReductions(_ tree: SourceFileSyntax) -> [AbsolutePosition] {
        Lint.Syntax.collect(MemberAccessExprSyntax.self, in: tree).compactMap { node in
            guard allocationReductions.contains(node.declName.baseName.text),
                let (call, transform) = allocationCall(node.base, named: allocationTransforms),
                allocationPassesTransform(call),
                !allocationIsLazy(transform.base),
                !allocationIsFirstFound(node, after: transform)
            else { return nil }
            return transform.declName.baseName.positionAfterSkippingLeadingTrivia
        }
    }

    private func allocationIsFirstFound(_ node: MemberAccessExprSyntax, after transform: MemberAccessExprSyntax) -> Swift::Bool {
        transform.declName.baseName.text == "compactMap" && node.declName.baseName.text == "first"
            && node.parent?.as(FunctionCallExprSyntax.self)?.calledExpression.id != node.id
    }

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
#endif
