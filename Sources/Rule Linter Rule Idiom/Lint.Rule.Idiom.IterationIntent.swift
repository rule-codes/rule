public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `counter loop iteration` = Lint.Rule(
        id: "counter loop iteration",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "counter loop iteration range",
                source: "func scan(items: [Int]) { for index in 0..<items.count { use(items[index]) } }",
                path: "Sources/Idiom Core/CounterLoop.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "counter loop iteration indices",
                source: "func scan(items: [Int]) { for index in items.indices { use(items[index]) } }",
                path: "Sources/Idiom Core/IndicesIteration.swift",
                expectation: .clean
            ),
            .init(
                id: "counter loop iteration elements",
                source: "func scan(items: [Int]) { for item in items { use(item) } }",
                path: "Sources/Idiom Core/ElementIteration.swift",
                expectation: .clean
            ),
            .init(
                id: "counter loop iteration plain range",
                source: "func scan(count: Int) { for layer in 0..<count { use(layer) } }",
                path: "Sources/Idiom Core/PlainRange.swift",
                expectation: .clean
            ),
            .init(
                id: "counter loop iteration run count",
                source: "func run(config: Config) { for _ in 0..<config.iteration.count { measure() } }",
                path: "Sources/Idiom Core/RunCount.swift",
                expectation: .clean
            ),
            .init(
                id: "counter loop iteration reversed",
                source: "func scan(items: [Int]) { for index in (0..<items.count).reversed() { use(items[index]) } }",
                path: "Sources/Idiom Core/ReversedLoop.swift",
                expectation: .findings(1)
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = IdiomIterationIntentVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            )
            visitor.walk(source.tree)
            return visitor.matches
        },
        repair: { source in
            let rewriter = IdiomIterationIntentRewriter(viewMode: .sourceAccurate)
            let rewritten = rewriter.visit(source.tree)
            guard rewriter.changed else { return .unchanged }
            return .edits([.rewrite(path: source.path, contents: rewritten.description)])
        }
    )
}

@usableFromInline
internal let idiomIterationIntentMessage: Swift::String =
    "[counter loop iteration] [IMPL-033]: `for <name> in 0..<items.count` "
    + "(or `.reversed()` of it) spells by hand the range that `items.indices` "
    + "names. Write `for index in items.indices` when the index is needed, "
    + "and `for item in items` when only the element is. A range that stands "
    + "for no collection (`0..<count`, `first...last`), or whose loop does not "
    + "subscript `items` with its counter, is not reported."

internal func idiomCountedLoop(_ node: ForStmtSyntax) -> (collection: ExprSyntax, reversed: Swift::Bool)? {
    guard let counted = idiomCountedCollection(node.sequence),
        let counter = node.pattern.as(IdentifierPatternSyntax.self)?.identifier.text
    else { return nil }
    final class Finder: SyntaxVisitor {
        let collection: Swift::String
        let counter: Swift::String
        var found = false
        init(collection: Swift::String, counter: Swift::String) {
            self.collection = collection
            self.counter = counter
            super.init(viewMode: .sourceAccurate)
        }
        override func visit(_ node: SubscriptCallExprSyntax) -> SyntaxVisitorContinueKind {
            if idiomUnqualified(node.calledExpression.trimmedDescription) == collection, node.arguments.count == 1,
                node.arguments.first?.expression.as(DeclReferenceExprSyntax.self)?.baseName.text == counter
            {
                found = true
            }
            return .visitChildren
        }
    }
    let finder = Finder(collection: idiomUnqualified(counted.collection.trimmedDescription), counter: counter)
    finder.walk(node.body)
    return finder.found ? counted : nil
}

internal func idiomCounterOnlySubscripts(_ node: ForStmtSyntax, collection: ExprSyntax) -> Swift::Bool {
    guard let counter = node.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { return false }
    final class Uses: SyntaxVisitor {
        let collection: Swift::String
        let counter: Swift::String
        var subscripts = 0
        var references = 0
        init(collection: Swift::String, counter: Swift::String) {
            self.collection = collection
            self.counter = counter
            super.init(viewMode: .sourceAccurate)
        }
        override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
            if node.baseName.text == counter { references += 1 }
            return .visitChildren
        }
        override func visit(_ node: SubscriptCallExprSyntax) -> SyntaxVisitorContinueKind {
            if idiomUnqualified(node.calledExpression.trimmedDescription) == collection, node.arguments.count == 1,
                node.arguments.first?.expression.as(DeclReferenceExprSyntax.self)?.baseName.text == counter
            {
                subscripts += 1
            }
            return .visitChildren
        }
    }
    let uses = Uses(collection: idiomUnqualified(collection.trimmedDescription), counter: counter)
    uses.walk(node.body)
    return uses.references == uses.subscripts
}

private func idiomUnqualified(_ text: Swift::String) -> Swift::String {
    text.hasPrefix("self.") ? Swift::String(text.dropFirst("self.".count)) : text
}

internal func idiomCountedCollection(_ expression: ExprSyntax) -> (collection: ExprSyntax, reversed: Swift::Bool)? {
    if let call = expression.as(FunctionCallExprSyntax.self),
        call.arguments.isEmpty, call.trailingClosure == nil,
        let member = call.calledExpression.as(MemberAccessExprSyntax.self),
        member.declName.baseName.text == "reversed",
        let base = member.base,
        let tuple = base.as(TupleExprSyntax.self), tuple.elements.count == 1,
        let only = tuple.elements.first, only.label == nil,
        let collection = idiomCountedRangeCollection(only.expression)
    {
        return (collection, true)
    }
    return idiomCountedRangeCollection(expression).map { ($0, false) }
}

private func idiomCountedRangeCollection(_ expression: ExprSyntax) -> ExprSyntax? {
    let parts: (lower: ExprSyntax, operator: Swift::String, upper: ExprSyntax)
    if let sequence = expression.as(SequenceExprSyntax.self) {
        let elements = Swift::Array(sequence.elements)
        guard elements.count == 3, let binary = elements[1].as(BinaryOperatorExprSyntax.self) else { return nil }
        parts = (elements[0], binary.operator.text, elements[2])
    } else if let infix = expression.as(InfixOperatorExprSyntax.self),
        let binary = infix.operator.as(BinaryOperatorExprSyntax.self)
    {
        parts = (infix.leftOperand, binary.operator.text, infix.rightOperand)
    } else {
        return nil
    }
    guard parts.operator == "..<",
        parts.lower.as(IntegerLiteralExprSyntax.self)?.literal.text == "0",
        let count = parts.upper.as(MemberAccessExprSyntax.self),
        count.declName.baseName.text == "count", count.declName.argumentNames == nil,
        let collection = count.base
    else { return nil }
    return collection
}

internal final class IdiomIterationIntentVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    var matches: [Diagnostic.Record] = []

    init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
        self.source = source
        self.severity = severity
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: ForStmtSyntax) -> SyntaxVisitorContinueKind {
        guard idiomCountedLoop(node) != nil else { return .visitChildren }
        let location = converter.location(for: node.forKeyword.positionAfterSkippingLeadingTrivia)
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "counter loop iteration",
                message: idiomIterationIntentMessage
            )
        )
        return .visitChildren
    }
}

internal final class IdiomIterationIntentRewriter: SyntaxRewriter {
    var changed: Swift::Bool = false

    override func visit(_ node: ForStmtSyntax) -> StmtSyntax {
        let visited = super.visit(node)
        guard let loop = visited.as(ForStmtSyntax.self),
            let counted = idiomCountedLoop(loop),
            idiomCounterOnlySubscripts(loop, collection: counted.collection)
        else { return visited }
        var sequence = ExprSyntax(
            MemberAccessExprSyntax(base: counted.collection.trimmed, name: .identifier("indices"))
        )
        if counted.reversed {
            sequence = ExprSyntax(
                FunctionCallExprSyntax(
                    calledExpression: ExprSyntax(MemberAccessExprSyntax(base: sequence, name: .identifier("reversed"))),
                    leftParen: .leftParenToken(),
                    arguments: LabeledExprListSyntax([]),
                    rightParen: .rightParenToken()
                )
            )
        }
        changed = true
        return StmtSyntax(
            loop.with(
                \.sequence,
                sequence.with(\.leadingTrivia, loop.sequence.leadingTrivia).with(\.trailingTrivia, loop.sequence.trailingTrivia)
            )
        )
    }
}
