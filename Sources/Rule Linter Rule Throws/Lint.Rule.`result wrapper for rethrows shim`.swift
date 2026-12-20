public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `result wrapper for rethrows shim` = Lint.Rule(
        id: "result wrapper for rethrows shim",
        default: .warning,
        controls: [
            .init(
                id: "result wrapper for rethrows shim map try",
                source: "func f() throws(Read.Error) { let output = values.map { try transform($0) } }",
                path: "Sources/Throws Consumer/RethrowsMap.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "result wrapper for rethrows shim map nonthrowing",
                source: "let output = values.map { transform($0) }",
                path: "Sources/Throws Consumer/NonthrowingMap.swift",
                expectation: .clean
            ),
            .init(
                id: "result wrapper for rethrows shim typed map boundary",
                source: "let output = try values.map { value throws(Read.Error) in "
                    + "try transform(value) }",
                path: "Sources/Throws Consumer/TypedThrowsMap.swift",
                expectation: .clean
            ),
            .init(
                id: "result wrapper for rethrows shim untyped context",
                source: "func f() throws { let output = try values.map { try transform($0) } }",
                path: "Sources/Throws Consumer/UntypedContext.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: source.tree)
                .flatMap(throwsRethrowsShimTries)
                .map { attempt in
                    Lint.Scope.record(
                        at: attempt.tryKeyword,
                        in: source,
                        severity: severity,
                        identifier: "result wrapper for rethrows shim",
                        message: throwsRethrowsResultShimMessage
                    )
                }
        }
    )
}

@usableFromInline
internal let throwsRethrowsResultShimMessage: Swift::String =
    "[result wrapper for rethrows shim] [IMPL-109]: stdlib `rethrows` higher-order "
    + "methods erase typed-throws to `any Error`. Materialise `Result<T, E>` "
    + "inside the closure, return it, and `try result.get()` outside."

@usableFromInline
internal let rethrowsMethodNames: Swift::Set<Swift::String> = [
    "map", "compactMap", "flatMap", "filter", "forEach", "reduce",
    "first", "contains", "allSatisfy", "min", "max",
    "drop", "prefix", "suffix", "split", "sorted",
]

private func throwsRethrowsShimIsInTypedContext(_ node: Syntax) -> Swift::Bool {
    var current = node.parent
    while let candidate = current {
        if let function = candidate.as(FunctionDeclSyntax.self) {
            return throwsIsTypedThrows(function.signature.effectSpecifiers?.throwsClause)
        }
        if let initializer = candidate.as(InitializerDeclSyntax.self) {
            return throwsIsTypedThrows(initializer.signature.effectSpecifiers?.throwsClause)
        }
        if let accessor = candidate.as(AccessorDeclSyntax.self) {
            return throwsIsTypedThrows(accessor.effectSpecifiers?.throwsClause)
        }
        if let closure = candidate.as(ClosureExprSyntax.self),
            let clause = closure.signature?.effectSpecifiers?.throwsClause
        {
            return throwsIsTypedThrows(clause)
        }
        current = candidate.parent
    }
    return false
}

private func throwsRethrowsShimTries(_ node: FunctionCallExprSyntax) -> [TryExprSyntax] {
    guard let name = node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text,
        rethrowsMethodNames.contains(name),
        throwsRethrowsShimIsInTypedContext(Syntax(node))
    else { return [] }
    var closures: [ClosureExprSyntax] = []
    if let trailing = node.trailingClosure { closures.append(trailing) }
    for additional in node.additionalTrailingClosures { closures.append(additional.closure) }
    for argument in node.arguments {
        if let closure = argument.expression.as(ClosureExprSyntax.self) {
            closures.append(closure)
        }
    }
    return closures.flatMap { closure -> [TryExprSyntax] in
        guard !throwsIsTypedThrows(closure.signature?.effectSpecifiers?.throwsClause) else {
            return []
        }
        return Lint.Syntax.collect(
            TryExprSyntax.self,
            in: closure,
            skipping: { $0.is(ClosureExprSyntax.self) || $0.is(FunctionDeclSyntax.self) },
            where: {
                $0.questionOrExclamationMark == nil
                    && !throwsClosureTryIsInsideMaterializingDoCatch(Syntax($0))
            }
        )
    }
}
