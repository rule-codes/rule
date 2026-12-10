public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `bitpattern rawvalue chain` = Lint.Rule(
        id: "bitpattern rawvalue chain",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "bitpattern rawvalue chain labeled raw value",
                source: "let value = Int(bitPattern: index.rawValue)",
                path: "Sources/Raw Value Core/BitPatternRawValue.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "bitpattern rawvalue chain typed argument",
                source: "let value = Int(bitPattern: index)",
                path: "Sources/Raw Value Core/BitPatternTyped.swift",
                expectation: .clean
            ),
            .init(
                id: "bitpattern rawvalue chain different label",
                source: "let value = Int(other: index.rawValue)",
                path: "Sources/Raw Value Core/OtherInitializer.swift",
                expectation: .clean
            ),
            .init(
                id: "bitpattern rawvalue chain nested in an expression",
                source: "let value = Int8(bitPattern: UInt8(v.rawValue >> 8))",
                path: "Sources/RawValue Consumer/Shifted.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            if Lint.Brand.owned(Lint.Brand.vocabulary, in: source) { return [] }
            return Lint.Syntax.collect(FunctionCallExprSyntax.self, in: source.tree).flatMap { node in
                node.arguments.compactMap { arg -> Diagnostic.Record? in
                    guard let label = arg.label, label.text == "bitPattern",
                        RawValueBitPatternVisitor.containsRawValueAccess(arg.expression)
                    else { return nil }
                    return source.record(
                        at: label,
                        severity: severity,
                        identifier: "bitpattern rawvalue chain",
                        message: bitpatternRawvalueChainMessage
                    )
                }
            }
        }
    )
}

private let bitpatternRawvalueChainMessage: Swift::String =
    "[bitpattern rawvalue chain] [CONV-016]: `init(bitPattern:)` whose argument chains "
    + "through `.rawValue` — including `Int(...)`, `UInt(...)`, `Int.init(...)`, "
    + "`self.init(...)`, and other syntactic equivalents — bypasses the canonical "
    + "preference hierarchy. Prefer `.retag()` / `.map()` (Tier 1/2) before resorting "
    + "to the [INFRA-002] integration overload — and when you do use the overload, "
    + "pass the typed value directly: `Int(bitPattern: foo)` not "
    + "`Int(bitPattern: foo.rawValue)`. If this site IS the [INFRA-002] integration "
    + "overload definition itself, escalate to supervisor and apply "
    + "`// swift-linter:disable:next bitpattern rawvalue chain` with a "
    + "`// REASON: <citation>` continuation."

internal enum RawValueBitPatternVisitor {
    /// The argument *is* a `.rawValue` access (through parentheses), not an
    /// expression that merely uses one, such as `UInt8(v.rawValue >> 8)`.
    static func containsRawValueAccess(_ expr: ExprSyntax) -> Swift::Bool {
        var current = expr
        while let tuple = current.as(TupleExprSyntax.self), tuple.elements.count == 1,
            let only = tuple.elements.first, only.label == nil
        {
            current = only.expression
        }
        guard let member = current.as(MemberAccessExprSyntax.self) else { return false }
        return member.declName.baseName.text == "rawValue"
    }
}
