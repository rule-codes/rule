public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `do throws for typed catch with throw` = Lint.Rule(
        id: "do throws for typed catch with throw",
        default: .warning,
        controls: [
            .init(
                id: "do throws for typed catch with throw bare do throw",
                source: "do { throw Read.Error.invalid } catch { handle(error) }",
                path: "Sources/Throws Consumer/BareDoThrow.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "do throws for typed catch with throw typed do",
                source: "do throws(Read.Error) { throw .invalid } catch { handle(error) }",
                path: "Sources/Throws Consumer/TypedDoThrow.swift",
                expectation: .clean
            ),
            .init(
                id: "do throws for typed catch with throw propagating try",
                source: "do { try load(); throw Read.Error.invalid } catch { handle(error) }",
                path: "Sources/Throws Consumer/DoTryAndThrow.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            source.records(
                for: DoStmtSyntax.self,
                where: throwsDoCatchTypedThrowErases,
                severity: severity,
                identifier: "do throws for typed catch with throw",
                message: throwsDoCatchTypedThrowMessage
            )
        }
    )
}

@usableFromInline
internal let throwsDoCatchTypedThrowMessage: Swift::String =
    "[do throws for typed catch with throw] [IMPL-075]: bare `do { throw … } "
    + "catch { … }` erases the concrete error type. Use "
    + "`do throws(E) { throw … } catch { … }`."

internal func throwsDoCatchTypedThrowErases(_ node: DoStmtSyntax) -> Swift::Bool {
    guard node.throwsClause == nil, !node.catchClauses.isEmpty else { return false }
    let nested: (Syntax) -> Swift::Bool = { $0.is(DoStmtSyntax.self) || $0.is(ClosureExprSyntax.self) }
    return Lint.Syntax.contains(ThrowStmtSyntax.self, in: node.body, skipping: nested)
        && !Lint.Syntax.contains(
            TryExprSyntax.self,
            in: node.body,
            skipping: nested,
            where: { $0.questionOrExclamationMark == nil }
        )
}
