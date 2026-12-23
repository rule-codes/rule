#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {

        public static let `for loop in result builder` = Lint.Rule.`for loop in result builder`(
            allowlist: `result builder for loop default allowlist`
        )

        public static func `for loop in result builder`(
            allowlist: Set<Swift::String>
        ) -> Lint.Rule {
            Lint.Rule(.`for loop in result builder`, suppression: .next) { source in
                if source.file.name.id.split(separator: "/", omittingEmptySubsequences: true).dropLast().contains("Tests") {
                    return []
                }
                return Lint.Syntax.collect(FunctionCallExprSyntax.self, in: source.tree).flatMap { node in
                    resultBuilderForLoopBraces(in: node, allowlist: allowlist).map { Lint.Rule.Site(at: $0) }
                }
            }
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
#endif
