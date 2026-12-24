#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `sort then extreme` = Lint.Rule(.`sort then extreme`, default: .warning) { source in
            allocationSites(in: source, at: allocationSortThenExtremes)
        }
    }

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
#endif
