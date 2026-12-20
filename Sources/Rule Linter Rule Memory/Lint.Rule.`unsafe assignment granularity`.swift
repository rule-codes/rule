public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `unsafe assignment granularity` = Lint.Rule(
        id: "unsafe assignment granularity",
        default: .warning,
        controls: [
            .init(
                id: "unsafe assignment granularity rhs only",
                source: "func store() { pointer.pointee = unsafe other.pointee }",
                path: "Sources/Memory Core/UnsafeAssignmentRHS.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unsafe assignment granularity whole expression",
                source: "func store() { unsafe (pointer.pointee = other.pointee) }",
                path: "Sources/Memory Core/UnsafeAssignmentWhole.swift",
                expectation: .clean
            ),
            .init(
                id: "unsafe assignment granularity safe destination",
                source: "func load() { count = unsafe pointer.pointee }",
                path: "Sources/Memory Core/UnsafeLoad.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = MemoryUnsafeAssignmentGranularityVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            )
            return visitor.matches(in: source.tree)
        }
    )
}

@usableFromInline
internal let memoryUnsafeAssignmentGranularityMessage: Swift::String =
    "[unsafe assignment granularity] [PATTERN-005b]/[MEM-SAFE-002]: "
    + "`<lvalue> = unsafe <expr>` marks only the RHS as unsafe, and `<lvalue>` "
    + "is itself an unsafe destination (a `.pointee` store, a pointer "
    + "subscript, or an already `unsafe`-marked sub-expression) — the "
    + "assignment to `<lvalue>` is uncovered. Wrap the entire "
    + "expression: `unsafe (<lvalue> = <expr>)`. Each unsafe operation "
    + "requires its own `unsafe` acknowledgment; expression granularity."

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
