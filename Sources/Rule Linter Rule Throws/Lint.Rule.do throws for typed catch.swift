#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `do throws for typed catch` = Lint.Rule(
            .`do throws for typed catch`,
            suppression: .next,
            repair: { source in
                guard let contents = throwsDoCatchTypedFixed(source) else { return .unchanged }
                return .edits([.rewrite(path: source.path, contents: contents)])
            }
        ) { source in
            let typed = throwsTypedFunctionNames(in: source.tree)
            return Lint.Syntax.collect(DoStmtSyntax.self, in: source.tree, where: { throwsDoCatchIsReported($0, typed: typed) })
                .map { Lint.Rule.Site($0) }
        }
    }

    internal func throwsDoCatchIsReported(_ node: DoStmtSyntax, typed: Swift::Set<Swift::String>) -> Swift::Bool {
        if let clause = node.throwsClause {
            guard let type = clause.type, ThrowsUntyped.isAnyError(type) else { return false }
            return throwsDoCallsTypedCallee(node, typed: typed)
        }
        guard !node.catchClauses.isEmpty else { return false }
        guard
            Lint.Syntax.contains(
                TryExprSyntax.self,
                in: node.body,
                skipping: { $0.is(DoStmtSyntax.self) || $0.is(ClosureExprSyntax.self) },
                where: { $0.questionOrExclamationMark == nil }
            )
        else { return false }
        guard node.catchClauses.allSatisfy({ $0.catchItems.isEmpty }) else { return false }
        let readsError = node.catchClauses.contains { clause in
            Lint.Syntax.contains(
                DeclReferenceExprSyntax.self,
                in: clause.body,
                where: { $0.baseName.text == "error" }
            )
        }
        guard readsError else { return false }
        return !throwsIsTypedRethrow(node, typed: typed)
    }

    internal func throwsTypedFunctionNames(in tree: SourceFileSyntax) -> Swift::Set<Swift::String> {
        var names: Swift::Set<Swift::String> = []
        for node in Lint.Syntax.collect(Syntax.self, in: tree) {
            if let function = node.as(FunctionDeclSyntax.self),
                function.signature.effectSpecifiers?.throwsClause?.type != nil
            {
                names.insert(function.name.text)
            }
            if let initializer = node.as(InitializerDeclSyntax.self),
                initializer.signature.effectSpecifiers?.throwsClause?.type != nil
            {
                names.insert("init")
            }
        }
        return names
    }

    internal func throwsIsTypedRethrow(_ node: DoStmtSyntax, typed: Swift::Set<Swift::String>) -> Swift::Bool {
        guard node.catchClauses.count == 1, let clause = node.catchClauses.first,
            clause.body.statements.count == 1,
            clause.body.statements.first?.item.as(ThrowStmtSyntax.self) != nil,
            let enclosing = throwsEnclosingThrowsClause(of: Syntax(node)),
            let type = enclosing.type, !ThrowsUntyped.isAnyError(type)
        else { return false }
        return !throwsDoCallsTypedCallee(node, typed: typed)
    }

    internal func throwsDoCallsTypedCallee(_ node: DoStmtSyntax, typed: Swift::Set<Swift::String>) -> Swift::Bool {
        var names: Swift::Set<Swift::String> = []
        var others: Swift::Set<Swift::String> = []
        for call in Lint.Syntax.collect(FunctionCallExprSyntax.self, in: node.body) {
            if let reference = call.calledExpression.as(DeclReferenceExprSyntax.self) {
                names.insert(reference.baseName.text)
            } else if let member = call.calledExpression.as(MemberAccessExprSyntax.self) {
                let name = member.declName.baseName.text
                let receiver = member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text
                if member.base == nil || receiver == "self" { names.insert(name) } else { others.insert(name) }
            }
        }
        let own = throwsEnclosingFunctionName(of: Syntax(node))
        return names.contains { typed.contains($0) } || others.contains { $0 != own && typed.contains($0) }
    }

    private func throwsEnclosingFunctionName(of node: Syntax) -> Swift::String? {
        var current = node.parent
        while let candidate = current {
            if let function = candidate.as(FunctionDeclSyntax.self) { return function.name.text }
            if candidate.is(InitializerDeclSyntax.self) { return "init" }
            if candidate.is(ClosureExprSyntax.self) || candidate.is(AccessorDeclSyntax.self) { return nil }
            current = candidate.parent
        }
        return nil
    }

    internal func throwsEnclosingThrowsClause(of node: Syntax) -> ThrowsClauseSyntax? {
        var current = node.parent
        while let candidate = current {
            if let function = candidate.as(FunctionDeclSyntax.self) {
                return function.signature.effectSpecifiers?.throwsClause
            }
            if let initializer = candidate.as(InitializerDeclSyntax.self) {
                return initializer.signature.effectSpecifiers?.throwsClause
            }
            if let accessor = candidate.as(AccessorDeclSyntax.self) { return accessor.effectSpecifiers?.throwsClause }
            if let closure = candidate.as(ClosureExprSyntax.self) {
                return closure.signature?.effectSpecifiers?.throwsClause
            }
            current = candidate.parent
        }
        return nil
    }
#endif
