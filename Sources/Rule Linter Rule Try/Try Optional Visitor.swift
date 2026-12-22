public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `try optional` = Lint.Rule(
        id: "try optional",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "try optional erased failure",
                source: "let value = try? load()",
                path: "Sources/Try Consumer/OptionalTry.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "try optional deferred cleanup",
                source: "func f() throws { defer { try? handle.close() }; try work() }",
                path: "Sources/Try Consumer/Cleanup.swift",
                expectation: .clean
            ),
            .init(
                id: "try optional in an expectation",
                source: "@Test func `loads`() { #expect((try? load()) == nil) }",
                path: "Tests/Try Consumer Tests/Load Tests.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "try optional propagating try",
                source: "let value = try load()",
                path: "Sources/Try Consumer/PropagatingTry.swift",
                expectation: .clean
            ),
            .init(
                id: "try optional forced try",
                source: "let value = try! load()",
                path: "Sources/Try Consumer/ForcedTry.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            Lint.Syntax.collect(TryExprSyntax.self, in: source.tree).compactMap { node -> Diagnostic.Record? in
                guard let mark = node.questionOrExclamationMark,
                    mark.tokenKind == .postfixQuestionMark,
                    !`Try Optional Visitor`.isCleanup(Syntax(node))
                else { return nil }
                return source.record(
                    at: mark,
                    severity: severity,
                    identifier: "try optional",
                    message: tryOptionalMessage
                )
            }
        }
    )
}

@usableFromInline
internal let tryOptionalMessage: Swift::String =
    "[try optional] feedback_prefer_typed_throws_over_try_optional: "
    + "`try?` swallows the thrown error and returns `nil`, erasing both the error type "
    + "and the error instance. Prefer typed throws (`throws(E)`) so the error path stays "
    + "explicit and recoverable. Past incident: `try? input.advance()` swallowed `EAGAIN` "
    + "causing the Linux hot-spin in the IO Notification.wait() site. If you genuinely "
    + "want to discard the error, use `do { ... } catch { }` with a catch that does "
    + "not read `error` (or `do throws(E) { ... } catch { }` when the callee's error "
    + "is TYPED), so the discard is local and visible. If the callee throws UNTYPED "
    + "(cross-module APIs such as a server's run loop or `try await task.value`) and "
    + "the failure matters, rethrow it as the caller's typed error: a bare "
    + "`do { try ... } catch { throw .wrapped(error) }` inside a function declared "
    + "`throws(E)` passes [IMPL-075]."

internal enum `Try Optional Visitor` {
}

extension `Try Optional Visitor` {
    static func isCleanup(_ syntax: Syntax) -> Swift::Bool {
        var current = syntax.parent
        while let candidate = current {
            if candidate.is(DeferStmtSyntax.self) { return true }
            if candidate.is(ClosureExprSyntax.self) || candidate.is(FunctionDeclSyntax.self)
                || candidate.is(InitializerDeclSyntax.self) || candidate.is(AccessorDeclSyntax.self)
            {
                return false
            }
            current = candidate.parent
        }
        return false
    }
}
