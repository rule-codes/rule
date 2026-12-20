public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `closure typed throws annotation` = Lint.Rule(
        id: "closure typed throws annotation",
        default: .warning,
        controls: [
            .init(
                id: "closure typed throws annotation inferred closure",
                source: "func read<E: Swift.Error>(_ values: [Int]) throws(E) { "
                    + "_ = values.map { try load($0) } }",
                path: "Sources/Throws Consumer/InferredThrowingClosure.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "closure typed throws annotation explicit closure",
                source: "func read<E: Swift.Error>(_ values: [Int]) throws(E) { "
                    + "_ = values.map { (value: Int) throws(E) -> Int in "
                    + "try load(value) } }",
                path: "Sources/Throws Consumer/TypedThrowingClosure.swift",
                expectation: .clean
            ),
            .init(
                id: "closure typed throws annotation expect throws boundary",
                source: "func read() throws(Read.Error) { "
                    + "#expect(throws: Read.Error.self) { try load() } }",
                path: "Sources/Throws Consumer/ExpectThrows.swift",
                expectation: .clean
            ),
            .init(
                id: "closure typed throws annotation untyped callee",
                source: "func scope<T>(_ body: () throws -> T) rethrows -> T { try body() }\n"
                    + "func read() throws(Read.Error) { _ = scope { try load() } }",
                path: "Sources/Throws Consumer/UntypedCallee.swift",
                expectation: .clean
            ),
            .init(
                id: "closure typed throws annotation typed callee",
                source: "func trapping<E>(_ body: () throws(E) -> Void) throws(E) { try body() }\n"
                    + "func read() throws(Read.Error) { trapping { try load() } }",
                path: "Sources/Throws Consumer/TypedCallee.swift",
                expectation: .findings(1)
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            ThrowsClosureAnnotationVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            ).matches(in: source.tree)
        }
    )
}

@usableFromInline
internal let throwsClosureAnnotationMessage: Swift::String =
    "[closure typed throws annotation] [API-ERR-004]: closure inside a "
    + "`throws(E)` context contains `try` but lacks an explicit "
    + "`throws(E)` annotation — Swift 6.2 infers `any Error` and erases "
    + "the typed throw."

internal func throwsIsTypedThrows(_ clause: ThrowsClauseSyntax?) -> Swift::Bool {
    guard let clause else { return false }
    return clause.type != nil
}

internal func throwsClosureIsInsideExpectThrows(_ node: ClosureExprSyntax) -> Swift::Bool {
    guard let parent = node.parent else { return false }
    guard let macro = parent.as(MacroExpansionExprSyntax.self) else { return false }
    guard macro.macroName.text == "expect" else { return false }
    for argument in macro.arguments {
        if argument.label?.text == "throws" {
            return true
        }
    }
    return false
}

internal func throwsClosureTryIsInsideMaterializingDoCatch(_ node: Syntax) -> Swift::Bool {
    var current: Syntax? = node.parent
    while let candidate = current {
        if let doStmt = candidate.as(DoStmtSyntax.self) {
            if !doStmt.catchClauses.isEmpty,
                doStmt.catchClauses.contains(where: throwsClosureCatchIsCatchAll),
                doStmt.catchClauses.allSatisfy(throwsClosureCatchIsNonPropagating)
            {
                return true
            }
        }
        if candidate.is(ClosureExprSyntax.self) { return false }
        current = candidate.parent
    }
    return false
}

internal func throwsClosureCatchIsCatchAll(_ clause: CatchClauseSyntax) -> Swift::Bool {
    clause.catchItems.isEmpty
        || clause.catchItems.allSatisfy { $0.pattern == nil && $0.whereClause == nil }
}

internal func throwsClosureCatchIsNonPropagating(_ clause: CatchClauseSyntax) -> Swift::Bool {
    !throwsClosureCatchPropagates(clause.body)
}

private let throwsClosureTypedStandardCallees: Swift.Set<Swift::String> = [
    "map", "flatMap", "compactMap",
]

internal func throwsClosureCalleeTakesTypedThrows(_ node: ClosureExprSyntax) -> Swift::Bool {
    var parent = node.parent
    if parent?.is(LabeledExprSyntax.self) == true { parent = parent?.parent?.parent }
    guard let call = parent?.as(FunctionCallExprSyntax.self) else { return true }
    let callee: Swift::String
    if let reference = call.calledExpression.as(DeclReferenceExprSyntax.self) {
        callee = reference.baseName.text
    } else if let member = call.calledExpression.as(MemberAccessExprSyntax.self) {
        callee = member.declName.baseName.text
    } else {
        return false
    }
    if throwsClosureTypedStandardCallees.contains(callee) { return true }
    return Lint.Syntax.contains(
        FunctionDeclSyntax.self,
        in: Syntax(node).root,
        where: { function in
            function.name.text == callee
                && function.signature.parameterClause.parameters.contains { parameter in
                    Lint.Syntax.contains(
                        FunctionTypeSyntax.self,
                        in: parameter.type,
                        where: { $0.effectSpecifiers?.throwsClause?.type != nil }
                    )
                }
        }
    )
}

internal func throwsClosureIsInTypedThrowsContext(_ node: ClosureExprSyntax) -> Swift::Bool {
    var current = node.parent
    while let candidate = current {
        if let function = candidate.as(FunctionDeclSyntax.self),
            throwsIsTypedThrows(function.signature.effectSpecifiers?.throwsClause)
        {
            return true
        }
        if let initializer = candidate.as(InitializerDeclSyntax.self),
            throwsIsTypedThrows(initializer.signature.effectSpecifiers?.throwsClause)
        {
            return true
        }
        if let accessor = candidate.as(AccessorDeclSyntax.self),
            throwsIsTypedThrows(accessor.effectSpecifiers?.throwsClause)
        {
            return true
        }
        if let closure = candidate.as(ClosureExprSyntax.self),
            throwsIsTypedThrows(closure.signature?.effectSpecifiers?.throwsClause)
        {
            return true
        }
        current = candidate.parent
    }
    return false
}

internal struct ThrowsClosureAnnotationVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
}

extension ThrowsClosureAnnotationVisitor {

    func matches(in tree: some SyntaxProtocol) -> [Diagnostic.Record] {
        Lint.Syntax.collect(ClosureExprSyntax.self, in: tree).compactMap(check)
    }

    private func check(_ node: ClosureExprSyntax) -> Diagnostic.Record? {
        guard !throwsIsTypedThrows(node.signature?.effectSpecifiers?.throwsClause) else { return nil }
        guard throwsClosureIsInTypedThrowsContext(node) else { return nil }
        guard !throwsClosureIsInsideExpectThrows(node) else { return nil }
        guard throwsClosureCalleeTakesTypedThrows(node) else { return nil }
        let hasTry = node.statements.contains { statement in
            Lint.Syntax.contains(
                TryExprSyntax.self,
                in: statement,
                skipping: { $0.is(ClosureExprSyntax.self) },
                where: {
                    $0.questionOrExclamationMark == nil
                        && !throwsClosureTryIsInsideMaterializingDoCatch(Syntax($0))
                }
            )
        }
        guard hasTry else { return nil }
        let position: AbsolutePosition =
            if let signature = node.signature {
                signature.positionAfterSkippingLeadingTrivia
            } else {
                node.leftBrace.positionAfterSkippingLeadingTrivia
            }
        let location = converter.location(for: position)
        return Diagnostic.Record(
            location: Source.Location(
                fileID: source.name.id,
                filePath: source.name.path,
                line: Text.Line.Number(UInt(location.line)),
                column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
            ),
            severity: severity,
            identifier: "closure typed throws annotation",
            message: throwsClosureAnnotationMessage
        )
    }
}
