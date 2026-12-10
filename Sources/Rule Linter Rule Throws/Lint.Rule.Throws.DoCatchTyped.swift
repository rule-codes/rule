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
            let visitor = ThrowsDoCatchTypedVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter,
                typed: throwsTypedFunctionNames(in: source.tree)
            )
            visitor.walk(source.tree)
            return visitor.matches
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

internal final class ThrowsDoCatchTypedVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    let typed: Swift::Set<Swift::String>
    var matches: [Diagnostic.Record] = []

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        typed: Swift::Set<Swift::String> = []
    ) {
        self.typed = typed
        self.source = source
        self.severity = severity
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    /// A catch that matches by pattern already names its types, and a catch that never reads
    /// `error` loses nothing to the erasure; neither is reported.
    override func visit(_ node: DoStmtSyntax) -> SyntaxVisitorContinueKind {
        guard throwsDoCatchIsReported(node, typed: typed) else { return .visitChildren }
        let location = converter.location(for: node.doKeyword.positionAfterSkippingLeadingTrivia)
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "do throws for typed catch",
                message: throwsDoCatchTypedMessage
            )
        )
        return .visitChildren
    }
}

/// Whether `node` is a bare `do` whose catch reads an erased `error`.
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
    let reader = ThrowsDoCatchErrorReader(viewMode: .sourceAccurate)
    for clause in node.catchClauses { reader.walk(clause.body) }
    guard reader.found else { return false }
    return !throwsIsTypedRethrow(node, typed: typed)
}

private final class ThrowsDoCatchErrorReader: SyntaxVisitor {
    var found = false

    override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
        if node.baseName.text == "error" { found = true }
        return .skipChildren
    }
}

/// The names of the functions and initializers the file declares with a typed `throws(E)`: a `do` that calls one of
/// them has an `E` to name, so its rethrow is not excused.
internal func throwsTypedFunctionNames(in tree: SourceFileSyntax) -> Swift::Set<Swift::String> {
    final class Collector: SyntaxVisitor {
        var names: Swift::Set<Swift::String> = []
        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
            if node.signature.effectSpecifiers?.throwsClause?.type != nil { names.insert(node.name.text) }
            return .visitChildren
        }
        override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
            if node.signature.effectSpecifiers?.throwsClause?.type != nil { names.insert("init") }
            return .visitChildren
        }
    }
    let collector = Collector(viewMode: .sourceAccurate)
    collector.walk(tree)
    return collector.names
}

/// `do { try call() } catch { throw .wrapped(error) }` inside a function declared `throws(E)`: the failure of an
/// untyped callee is rethrown as the caller's typed error, which `do throws(E)` cannot spell because the callee has no
/// `E`. One catch-all whose body is a single `throw`, a typed enclosing declaration, and no callee of the `do` that the
/// file declares typed.
internal func throwsIsTypedRethrow(_ node: DoStmtSyntax, typed: Swift::Set<Swift::String>) -> Swift::Bool {
    guard node.catchClauses.count == 1, let clause = node.catchClauses.first,
        clause.body.statements.count == 1,
        clause.body.statements.first?.item.as(ThrowStmtSyntax.self) != nil,
        let enclosing = throwsEnclosingThrowsClause(of: Syntax(node)),
        let type = enclosing.type, !ThrowsUntypedVisitor.isAnyError(type)
    else { return false }
    let callees = ThrowsDoCatchCalleeFinder(viewMode: .sourceAccurate)
    callees.walk(node.body)
    let own = throwsEnclosingFunctionName(of: Syntax(node))
    return !callees.names.contains { typed.contains($0) } && !callees.own.contains { $0 != own && typed.contains($0) }
}

/// The name of the function that directly encloses `node`: a wrapper named like the API it wraps (`func run()` around
/// `try app.run()`) declares that name itself, which says nothing about the callee's error type.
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

/// The throws clause of the declaration or closure that directly encloses `node`.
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

/// The names of the functions called in a `do` body: the last component of each call. `own` holds those called on
/// a receiver other than `self`, which may be another type's function of the enclosing function's own name.
private final class ThrowsDoCatchCalleeFinder: SyntaxVisitor {
    var names: Swift::Set<Swift::String> = []
    var own: Swift::Set<Swift::String> = []

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        if let reference = node.calledExpression.as(DeclReferenceExprSyntax.self) {
            names.insert(reference.baseName.text)
        } else if let member = node.calledExpression.as(MemberAccessExprSyntax.self) {
            let name = member.declName.baseName.text
            let receiver = member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text
            if member.base == nil || receiver == "self" { names.insert(name) } else { own.insert(name) }
        }
        return .visitChildren
    }
}
