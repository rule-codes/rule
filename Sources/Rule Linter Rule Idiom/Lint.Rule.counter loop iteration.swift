#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `counter loop iteration` = Lint.Rule(
            .`counter loop iteration`,
            suppression: .next,
            repair: { source in
                let rewriter = IdiomIterationIntentRewriter(arrays: idiomArrayBindings(source.tree))
                let rewritten = rewriter.visit(source.tree)
                guard rewriter.changed else { return .unchanged }
                return .edits([.rewrite(path: source.path, contents: rewritten.description)])
            }
        ) { source in
            Lint.Syntax.collect(ForStmtSyntax.self, in: source.tree, where: { idiomCountedLoop($0) != nil }).map { Lint.Rule.Site($0) }
        }
    }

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
#endif
