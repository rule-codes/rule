internal import Lint
internal import SwiftSyntax

/// The file with `throws(E)` written on each reported `do` whose error type the file itself states.
///
/// The type is stated when every `try` of the `do` body marks one call, by its bare name or on `self`, of a function
/// the file declares with `throws(E)` in the same type as the `do`, or at file scope; the functions of that name
/// agree on `E`; and the call's arguments hold no other call, whose failure would be of another type. A `do` is left
/// as it is when its body throws by itself, when a `try` is inside a closure, or when a catch casts or tests the
/// error, which a typed `error` would make a warning.
internal func throwsDoCatchTypedFixed(_ source: borrowing Lint.Source.Parsed) -> Swift::String? {
    guard !source.tree.hasError else { return nil }
    let declarations = ThrowsTypedDeclarationCollector(viewMode: .sourceAccurate)
    declarations.walk(source.tree)
    let rewriter = ThrowsDoCatchTypedRewriter(
        typed: throwsTypedFunctionNames(in: source.tree),
        declarations: declarations.declarations
    )
    let rewritten = rewriter.visit(source.tree)
    return rewriter.changed ? rewritten.description : nil
}

/// The type a declaration or `do` sits in: the name its `extension` extends or its type declares, outermost first;
/// empty at file scope.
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

private final class ThrowsTypedDeclarationCollector: SyntaxVisitor {
    /// For each function name, the error type and type context of every declaration; `nil` for a declaration that
    /// throws no stated type.
    var declarations: [Swift::String: [(type: TypeSyntax?, context: Swift::String)]] = [:]

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        declarations[node.name.text, default: []].append(
            (node.signature.effectSpecifiers?.throwsClause?.type, throwsTypeContext(of: Syntax(node)))
        )
        return .visitChildren
    }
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
        let finder = ThrowsDoBodyFinder(viewMode: .sourceAccurate)
        finder.walk(node.body)
        guard !finder.opaque, !finder.tries.isEmpty else { return nil }
        var types: [Swift::String: TypeSyntax] = [:]
        for expression in finder.tries {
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

/// The name of the one function `expression` calls, by its bare name or on `self`, with no call in its arguments.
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
    final class Calls: SyntaxVisitor {
        var found = false
        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            found = true
            return .skipChildren
        }
        override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind {
            found = true
            return .skipChildren
        }
        override func visit(_ node: SubscriptCallExprSyntax) -> SyntaxVisitorContinueKind {
            found = true
            return .skipChildren
        }
        override func visit(_ node: MacroExpansionExprSyntax) -> SyntaxVisitorContinueKind {
            found = true
            return .skipChildren
        }
    }
    let calls = Calls(viewMode: .sourceAccurate)
    calls.walk(call.arguments)
    return calls.found ? nil : name
}

/// The `try` expressions that throw out of a `do` body, and whether anything in it throws in a way this repair does
/// not read: a `throw` statement, or a `try` inside a closure or a nested `do`.
private final class ThrowsDoBodyFinder: SyntaxVisitor {
    var tries: [TryExprSyntax] = []
    var opaque = false

    override func visit(_ node: TryExprSyntax) -> SyntaxVisitorContinueKind {
        if node.questionOrExclamationMark == nil { tries.append(node) }
        return .skipChildren
    }

    override func visit(_ node: ThrowStmtSyntax) -> SyntaxVisitorContinueKind {
        opaque = true
        return .skipChildren
    }

    override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind {
        if throwsContainsTry(Syntax(node)) { opaque = true }
        return .skipChildren
    }

    override func visit(_ node: DoStmtSyntax) -> SyntaxVisitorContinueKind {
        if throwsContainsTry(Syntax(node)) { opaque = true }
        return .skipChildren
    }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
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
