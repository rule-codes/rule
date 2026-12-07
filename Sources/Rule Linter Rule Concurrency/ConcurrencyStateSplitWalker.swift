import Lint
internal import SwiftSyntax

/// Walks one function body in source order, recording for each stored property whether it was last read or written
/// and at which step, the step of the last `await`, and the properties each local was copied from.
internal final class ConcurrencyStateSplitWalker: SyntaxVisitor {
    enum Access { case read, write }

    var properties: Swift::Set<Swift::String>
    let isolated: Swift::String?
    var positions: Swift::Set<AbsolutePosition> = []
    private var step = 0
    private var lastAwait = -1
    private var last: [Swift::String: (Access, Swift::Int)] = [:]
    private var derived: [Swift::String: (Swift::Set<Swift::String>, Swift::Int)] = [:]
    private var reads: [Swift::Set<Swift::String>] = []

    init(properties: Swift::Set<Swift::String>, isolated: Swift::String?) {
        self.properties = properties
        self.isolated = isolated
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

    override func visitPost(_ node: AwaitExprSyntax) { suspend() }

    override func visit(_ node: ForStmtSyntax) -> SyntaxVisitorContinueKind {
        guard node.awaitKeyword != nil else { return .visitChildren }
        walk(node.sequence)
        suspend()
        walk(node.body)
        return .skipChildren
    }

    override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
        for binding in node.bindings {
            reads.append([])
            if let initializer = binding.initializer { walk(initializer.value) }
            let copied = reads.removeLast()
            guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { continue }
            if isolated == nil { properties.remove(name) }
            if copied.isEmpty {
                derived[name] = nil
            } else {
                derived[name] = (copied, step)
            }
            if let index = reads.indices.last { reads[index].formUnion(copied) }
        }
        return .skipChildren
    }

    override func visit(_ node: InfixOperatorExprSyntax) -> SyntaxVisitorContinueKind {
        if node.operator.is(AssignmentExprSyntax.self) {
            walk(node.rightOperand)
            write(node.leftOperand, compound: false)
            return .skipChildren
        }
        if let binary = node.operator.as(BinaryOperatorExprSyntax.self), concurrencyIsCompoundAssignment(binary.operator.text) {
            walk(node.rightOperand)
            write(node.leftOperand, compound: true)
            return .skipChildren
        }
        return .visitChildren
    }

    override func visit(_ node: SequenceExprSyntax) -> SyntaxVisitorContinueKind {
        guard let (target, compound, value) = concurrencyAssignment(node) else { return .visitChildren }
        for element in value { walk(element) }
        write(target, compound: compound)
        return .skipChildren
    }

    override func visit(_ node: SubscriptCallExprSyntax) -> SyntaxVisitorContinueKind {
        if property(node.calledExpression) != nil { checkIndex(node) }
        return .visitChildren
    }

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        guard let name = property(ExprSyntax(node)) else { return .visitChildren }
        read(name)
        return .skipChildren
    }

    override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
        if let name = property(ExprSyntax(node)) { read(name) }
        return .skipChildren
    }

    private func suspend() {
        step += 1
        lastAwait = step
        step += 1
    }

    private func read(_ name: Swift::String) {
        step += 1
        last[name] = (.read, step)
        if let index = reads.indices.last { reads[index].insert(name) }
    }

    /// The stored property an expression names: `count` and `self.count` in an actor, `actor.count` for an
    /// `isolated actor` parameter.
    private func property(_ expression: ExprSyntax) -> Swift::String? {
        if let reference = expression.as(DeclReferenceExprSyntax.self) {
            guard isolated == nil, properties.contains(reference.baseName.text) else { return nil }
            if let member = reference.parent?.as(MemberAccessExprSyntax.self), member.declName.id == reference.id { return nil }
            return reference.baseName.text
        }
        guard let member = expression.as(MemberAccessExprSyntax.self),
            let base = member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text
        else { return nil }
        let name = member.declName.baseName.text
        if let isolated { return base == isolated ? name : nil }
        return base == "self" && properties.contains(name) ? name : nil
    }

    /// The property an assignment's left side writes: `count`, `self.count`, `items[i]` or `state.field`.
    private func root(_ expression: ExprSyntax) -> Swift::String? {
        if let name = property(expression) { return name }
        if let subscriptCall = expression.as(SubscriptCallExprSyntax.self) { return root(subscriptCall.calledExpression) }
        if let member = expression.as(MemberAccessExprSyntax.self), let base = member.base { return root(base) }
        return nil
    }

    private func write(_ target: ExprSyntax, compound: Swift::Bool) {
        if let subscriptCall = target.as(SubscriptCallExprSyntax.self) {
            if property(subscriptCall.calledExpression) != nil { checkIndex(subscriptCall) }
            walk(subscriptCall.arguments)
        }
        guard let name = root(target) else {
            walk(target)
            return
        }
        if compound { read(name) }
        if let (access, at) = last[name], access == .read, at < lastAwait {
            positions.insert(target.positionAfterSkippingLeadingTrivia)
        }
        step += 1
        last[name] = (.write, step)
    }

    /// An index copied from a property before the last `await`, with that property not read since.
    private func checkIndex(_ node: SubscriptCallExprSyntax) {
        for argument in node.arguments {
            for token in argument.expression.tokens(viewMode: .sourceAccurate) {
                guard let (sources, at) = derived[token.text], at < lastAwait else { continue }
                let stale = sources.contains { source in
                    guard let (_, accessed) = last[source] else { return true }
                    return accessed < lastAwait
                }
                if stale { positions.insert(node.positionAfterSkippingLeadingTrivia) }
            }
        }
    }
}
