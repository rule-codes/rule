#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `unsafe assignment granularity` = Lint.Rule(.`unsafe assignment granularity`) { source in
            MemoryUnsafeAssignmentGranularityVisitor.sites(in: source.tree)
        }
    }

    internal func memoryUnsafeAssignmentGranularityLHSIsUnsafeDestination(
        _ lhs: ExprSyntax
    ) -> Swift::Bool {
        var isUnsafeDestination = false
        Lint.Syntax.walk(in: lhs) { node in
            if isUnsafeDestination { return .skipChildren }
            if node.is(UnsafeExprSyntax.self) {
                isUnsafeDestination = true
                return .skipChildren
            }
            if let member = node.as(MemberAccessExprSyntax.self),
                member.declName.baseName.text == "pointee"
            {
                isUnsafeDestination = true
                return .skipChildren
            }
            if let subscriptCall = node.as(SubscriptCallExprSyntax.self) {
                let baseText = subscriptCall.calledExpression.trimmedDescription.lowercased()
                if baseText.contains("pointer") || baseText.contains("unsafe") {
                    isUnsafeDestination = true
                    return .skipChildren
                }
            }
            return .visitChildren
        }
        return isUnsafeDestination
    }
#endif
