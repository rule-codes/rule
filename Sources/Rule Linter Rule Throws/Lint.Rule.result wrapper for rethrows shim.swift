#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `result wrapper for rethrows shim` = Lint.Rule(.`result wrapper for rethrows shim`) { source in
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: source.tree)
                .flatMap(throwsRethrowsShimTries)
                .map { Lint.Rule.Site($0.tryKeyword) }
        }
    }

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
#endif
