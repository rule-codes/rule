public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `chained rawvalue access` = Lint.Rule(
        id: "chained rawvalue access",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "chained rawvalue access member chain",
                source: "let normalized = value.rawValue.lowercased()",
                path: "Sources/Raw Value Core/ChainedAccess.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "chained rawvalue access terminal access",
                source: "let raw = value.rawValue",
                path: "Sources/Raw Value Core/TerminalAccess.swift",
                expectation: .clean
            ),
            .init(
                id: "chained rawvalue access raw-valued enum of the package",
                source: "public enum Token: String { case keepAlive = \"keep-alive\" }\n"
                    + "func spelling(_ token: Token) -> String { token.rawValue.lowercased() }",
                path: "Sources/Raw Value Core/Token.swift",
                expectation: .clean
            ),
            .init(
                id: "chained rawvalue access raw type spelled with its module",
                source: "public enum Token: Swift.String { case keepAlive = \"keep-alive\" }\n"
                    + "func spelling(_ token: Token) -> String { token.rawValue.lowercased() }",
                path: "Sources/Raw Value Core/Token.swift",
                expectation: .clean
            ),
            .init(
                id: "chained rawvalue access string boundary",
                source: #"let example = "value.rawValue.lowercased()""#,
                path: "Tests/Raw Value Tests/ChainExample.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            if Lint.Brand.owned(Lint.Brand.vocabulary, in: source) { return [] }
            return Lint.Syntax.collect(MemberAccessExprSyntax.self, in: source.tree).compactMap { node -> Diagnostic.Record? in
                guard let base = node.base else { return nil }
                let unwrapped = `Raw Value Chain Visitor`.peelParens(base)
                guard let baseAccess = unwrapped.as(MemberAccessExprSyntax.self),
                    baseAccess.declName.baseName.text == "rawValue"
                else { return nil }
                if let receiver = baseAccess.base,
                    rawValueReceiverIsRawValuedEnum(receiver, at: Syntax(node), index: source.index)
                {
                    return nil
                }
                return source.record(
                    at: node.declName.baseName,
                    severity: severity,
                    identifier: "chained rawvalue access",
                    message: chainedRawvalueAccessMessage
                )
            }
        }
    )
}

private let chainedRawvalueAccessMessage: Swift::String =
    "[chained rawvalue access] [CONV-016]: chaining `.rawValue.method()` (or "
    + "paren-wrapped `(x.rawValue).method()`, which is semantically identical) escapes "
    + "the typed system. Prefer `.retag()` (Tier 1) / `.map()` (Tier 2) / `Type.min(a, b)` "
    + "/ a typed accessor exposed by the wrapper, per [INFRA-103]. If the wrapper IS "
    + "what this site implements (typed-system bottom-out), escalate to supervisor and "
    + "apply `// swift-linter:disable:next chained rawvalue access` with a "
    + "`// REASON: <citation>` continuation. An enum of the package with a raw type "
    + "(`enum Token: String`) does not fire when the receiver is a parameter of that type or is "
    + "named for it: its raw value is its spelling, not a wrapper's storage."

internal enum `Raw Value Chain Visitor` {
}

extension `Raw Value Chain Visitor` {
    static func peelParens(_ expr: ExprSyntax) -> ExprSyntax {
        var current = expr
        while true {
            if let tuple = current.as(TupleExprSyntax.self),
                tuple.elements.count == 1,
                let only = tuple.elements.first?.expression,
                tuple.elements.first?.label == nil
            {
                current = only
                continue
            }
            if let optionalChain = current.as(OptionalChainingExprSyntax.self) {
                current = optionalChain.expression
                continue
            }
            if let forceUnwrap = current.as(ForceUnwrapExprSyntax.self) {
                current = forceUnwrap.expression
                continue
            }
            break
        }
        return current
    }
}
