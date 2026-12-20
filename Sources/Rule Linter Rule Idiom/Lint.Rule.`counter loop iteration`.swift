public import Lint
internal import Linter_Rule_Scope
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
            source.records(
                for: ForStmtSyntax.self,
                where: { idiomCountedLoop($0) != nil },
                severity: severity,
                identifier: "counter loop iteration",
                message: idiomIterationIntentMessage
            )
        },
        repair: { source in
            let rewriter = IdiomIterationIntentRewriter(arrays: idiomArrayBindings(source.tree))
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
    let collection = idiomUnqualified(counted.collection.trimmedDescription)
    let found = Lint.Syntax.contains(
        SubscriptCallExprSyntax.self,
        in: node.body,
        where: { call in
            idiomSubscripts(call, collection: collection, counter: counter)
        }
    )
    return found ? counted : nil
}

internal func idiomCounterOnlySubscripts(_ node: ForStmtSyntax, collection: ExprSyntax) -> Swift::Bool {
    guard let counter = node.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { return false }
    let name = idiomUnqualified(collection.trimmedDescription)
    let references = Lint.Syntax.collect(DeclReferenceExprSyntax.self, in: node.body, where: { $0.baseName.text == counter })
    let subscripts = Lint.Syntax.collect(
        SubscriptCallExprSyntax.self,
        in: node.body,
        where: { call in
            idiomSubscripts(call, collection: name, counter: counter)
        }
    )
    return references.count == subscripts.count
}

private func idiomSubscripts(_ node: SubscriptCallExprSyntax, collection: Swift::String, counter: Swift::String) -> Swift::Bool {
    idiomUnqualified(node.calledExpression.trimmedDescription) == collection && node.arguments.count == 1
        && node.arguments.first?.expression.as(DeclReferenceExprSyntax.self)?.baseName.text == counter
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
