#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal func throwsDoCatchTypedFixed(_ source: borrowing Lint.Source.Parsed) -> Swift::String? {
        guard !source.tree.hasError else { return nil }
        var declarations: [Swift::String: [(type: TypeSyntax?, context: Swift::String)]] = [:]
        for function in Lint.Syntax.collect(FunctionDeclSyntax.self, in: source.tree) {
            declarations[function.name.text, default: []].append(
                (function.signature.effectSpecifiers?.throwsClause?.type, throwsTypeContext(of: Syntax(function)))
            )
        }
        let rewriter = ThrowsDoCatchTypedRewriter(
            typed: throwsTypedFunctionNames(in: source.tree),
            declarations: declarations
        )
        let rewritten = rewriter.visit(source.tree)
        return rewriter.changed ? rewritten.description : nil
    }

    private func throwsTypeContext(of node: Syntax) -> Swift::String {
        var names: [Swift::String] = []
        var current = node.parent
        while let candidate = current {
            if let extensionDecl = candidate.as(ExtensionDeclSyntax.self) {
                names.append(extensionDecl.extendedType.trimmedDescription)
            } else if let group = candidate.asProtocol((any NamedDeclSyntax).self),
                candidate.asProtocol((any DeclGroupSyntax).self) != nil
            {
                names.append(group.name.text)
            }
            current = candidate.parent
        }
        return names.reversed().joined(separator: ".")
    }

    private final class ThrowsDoCatchTypedRewriter: SyntaxRewriter {
        let typed: Swift::Set<Swift::String>
        let declarations: [Swift::String: [(type: TypeSyntax?, context: Swift::String)]]
        var changed = false

        init(
            typed: Swift::Set<Swift::String>,
            declarations: [Swift::String: [(type: TypeSyntax?, context: Swift::String)]]
        ) {
            self.typed = typed
            self.declarations = declarations
            super.init()
        }

        override func visit(_ node: DoStmtSyntax) -> StmtSyntax {
            guard throwsDoCatchIsReported(node, typed: typed), let type = errorType(of: node) else {
                return super.visit(node)
            }
            changed = true
            let clause = ThrowsClauseSyntax(
                throwsSpecifier: .keyword(.throws),
                leftParen: .leftParenToken(),
                type: type.with(\.leadingTrivia, []).with(\.trailingTrivia, []),
                rightParen: .rightParenToken(trailingTrivia: .space)
            )
            return super.visit(
                node
                    .with(\.doKeyword, node.doKeyword.with(\.trailingTrivia, .space))
                    .with(\.throwsClause, clause)
                    .with(\.body, node.body.with(\.leadingTrivia, []))
            )
        }

        private func errorType(of node: DoStmtSyntax) -> TypeSyntax? {
            guard !throwsTriviaHasComment(node.doKeyword.trailingTrivia),
                !throwsTriviaHasComment(node.body.leftBrace.leadingTrivia)
            else { return nil }
            for clause in node.catchClauses {
                for token in clause.body.tokens(viewMode: .sourceAccurate)
                where token.tokenKind == .keyword(.as) || token.tokenKind == .keyword(.is) {
                    return nil
                }
            }
            let context = throwsTypeContext(of: Syntax(node))
            guard let tries = throwsDoBodyTries(node.body), !tries.isEmpty else { return nil }
            var types: [Swift::String: TypeSyntax] = [:]
            for expression in tries {
                guard let name = throwsSoleCallee(of: expression.expression), let declared = declarations[name] else {
                    return nil
                }
                let reachable = declared.filter { $0.context == context || $0.context.isEmpty }
                guard !reachable.isEmpty, reachable.count == declared.count else { return nil }
                for declaration in reachable {
                    guard let type = declaration.type else { return nil }
                    types[type.trimmedDescription] = type
                }
            }
            guard types.count == 1, let type = types.first, type.key != "any Error", type.key != "any Swift.Error"
            else { return nil }
            return type.value
        }
    }

    private func throwsSoleCallee(of expression: ExprSyntax) -> Swift::String? {
        var current = expression
        while true {
            if let awaited = current.as(AwaitExprSyntax.self) {
                current = awaited.expression
            } else if let marked = current.as(UnsafeExprSyntax.self) {
                current = marked.expression
            } else {
                break
            }
        }
        guard let call = current.as(FunctionCallExprSyntax.self), call.trailingClosure == nil,
            call.additionalTrailingClosures.isEmpty
        else { return nil }
        let name: Swift::String
        if let reference = call.calledExpression.as(DeclReferenceExprSyntax.self) {
            name = reference.baseName.text
        } else if let member = call.calledExpression.as(MemberAccessExprSyntax.self),
            member.base?.as(DeclReferenceExprSyntax.self)?.baseName.tokenKind == .keyword(.self)
        {
            name = member.declName.baseName.text
        } else {
            return nil
        }
        let calls = Lint.Syntax.contains(
            Syntax.self,
            in: call.arguments,
            where: {
                $0.is(FunctionCallExprSyntax.self) || $0.is(ClosureExprSyntax.self)
                    || $0.is(SubscriptCallExprSyntax.self) || $0.is(MacroExpansionExprSyntax.self)
            }
        )
        return calls ? nil : name
    }

    private func throwsDoBodyTries(_ body: CodeBlockSyntax) -> [TryExprSyntax]? {
        var tries: [TryExprSyntax] = []
        var opaque = false
        Lint.Syntax.walk(in: body) { node in
            if let attempt = node.as(TryExprSyntax.self) {
                if attempt.questionOrExclamationMark == nil { tries.append(attempt) }
                return .skipChildren
            }
            if node.is(ThrowStmtSyntax.self) {
                opaque = true
                return .skipChildren
            }
            if node.is(ClosureExprSyntax.self) || node.is(DoStmtSyntax.self) {
                if throwsContainsTry(node) { opaque = true }
                return .skipChildren
            }
            if node.is(FunctionDeclSyntax.self) { return .skipChildren }
            return .visitChildren
        }
        return opaque ? nil : tries
    }

    private func throwsContainsTry(_ node: Syntax) -> Swift::Bool {
        node.tokens(viewMode: .sourceAccurate).contains { $0.tokenKind == .keyword(.try) }
    }

    private func throwsTriviaHasComment(_ trivia: Trivia) -> Swift::Bool {
        trivia.contains { piece in
            switch piece {
            case .lineComment, .blockComment, .docLineComment, .docBlockComment, .unexpectedText: true
            default: false
            }
        }
    }
#endif
