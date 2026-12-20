public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `do throws for typed catch` = Lint.Rule(
        id: "do throws for typed catch",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "do throws for typed catch bare do try",
                source: "do { try load() } catch { handle(error) }",
                path: "Sources/Throws Consumer/BareDoTry.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "do throws for typed catch typed do",
                source: "do throws(Read.Error) { try load() } catch { handle(error) }",
                path: "Sources/Throws Consumer/TypedDoTry.swift",
                expectation: .clean
            ),
            .init(
                id: "do throws for typed catch optional try",
                source: "do { _ = try? load() } catch { handle(error) }",
                path: "Sources/Throws Consumer/OptionalDoTry.swift",
                expectation: .clean
            ),
            .init(
                id: "do throws for typed catch error unused",
                source: "do { try load() } catch { fallback() }",
                path: "Sources/Throws Consumer/UnusedErrorDoTry.swift",
                expectation: .clean
            ),
            .init(
                id: "do throws for typed catch cast pattern",
                source: "do { try load() } catch let failure as Read.Error { handle(failure) } catch { log(error) }",
                path: "Sources/Throws Consumer/CastPatternDoTry.swift",
                expectation: .clean
            ),
            .init(
                id: "do throws for typed catch rethrown as the caller's typed error",
                source: "func run() throws(Server.Error) { do { try app.run() } catch { throw .run(error) } }",
                path: "Sources/Throws Consumer/RethrowDoTry.swift",
                expectation: .clean
            ),
            .init(
                id: "do throws for typed catch rethrown from a callee typed in the file",
                source: "func load() throws(Read.Error) {}\n"
                    + "func run() throws(Server.Error) { do { try load() } catch { throw .read(error) } }",
                path: "Sources/Throws Consumer/RethrowTypedDoTry.swift",
                expectation: .findings(1)
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let typed = throwsTypedFunctionNames(in: source.tree)
            return source.records(
                for: DoStmtSyntax.self,
                where: { throwsDoCatchIsReported($0, typed: typed) },
                severity: severity,
                identifier: "do throws for typed catch",
                message: throwsDoCatchTypedMessage
            )
        },
        repair: { source in
            guard let contents = throwsDoCatchTypedFixed(source) else { return .unchanged }
            return .edits([.rewrite(path: source.path, contents: contents)])
        }
    )
}

@usableFromInline
internal let throwsDoCatchTypedMessage: Swift::String =
    "[do throws for typed catch] [IMPL-075]: bare `do { try ... } catch { }` "
    + "erases the concrete error type. Use `do throws(E) { try ... } catch { }` "
    + "to preserve `E` in the catch binding."
    + " If the callee throws UNTYPED (cross-module APIs such as a server's run "
    + "loop or `try await task.value`) there is no `E` to name: rethrow it as the "
    + "caller's typed error instead — a bare `do` with one `catch { throw ... }` "
    + "inside a function declared `throws(E)` is not reported, unless the file "
    + "itself declares a callee of the `do` with a typed `throws(...)`. A catch "
    + "that discards the failure without reading `error` is not reported either."

internal func throwsDoCatchIsReported(_ node: DoStmtSyntax, typed: Swift::Set<Swift::String>) -> Swift::Bool {
    if node.throwsClause != nil { return false }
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
    return !names.contains { typed.contains($0) } && !others.contains { $0 != own && typed.contains($0) }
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
