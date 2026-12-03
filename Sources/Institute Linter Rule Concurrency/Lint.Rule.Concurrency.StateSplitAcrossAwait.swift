public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// Actor state read before an await is not written after it (rule-codes/issues#20). An actor is reentrant: every
    /// `await` lets another call run, so a method that reads a stored property, awaits, then writes it (or indexes
    /// with a value it copied from it) acts on a stale read. The walk is in source order and ignores branches, so a
    /// guard that re-checks is a false finding; a directive with a `// REASON:` covers it.
    public static let `state split across await` = Lint.Rule(
        id: "state split across await",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "state split across await stale write",
                source: "actor Counter { var count = 0\nfunc step() async { let n = count; await work(); count = n + 1 } }",
                path: "Sources/Concurrency Consumer/Counter.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "state split across await write before",
                source: "actor Counter { var count = 0\nfunc step() async { count += 1; await work() } }",
                path: "Sources/Concurrency Consumer/Counter.swift",
                expectation: .clean
            ),
            .init(
                id: "state split across await read after",
                source: "actor Counter { var count = 0\nfunc step() async { await work(); let n = count; count = n + 1 } }",
                path: "Sources/Concurrency Consumer/Counter.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = ConcurrencyStateSplitVisitor(index: source.index)
            visitor.walk(source.tree)
            return visitor.positions.sorted().map { position in
                concurrencyRecord(
                    position,
                    in: source,
                    severity: severity,
                    identifier: "state split across await",
                    message: concurrencyStateSplitMessage
                )
            }
        }
    )
}

internal let concurrencyStateSplitMessage: Swift::String =
    "[state split across await]: this acts on actor state read before an `await`; another call may have changed it "
    + "while this one was suspended. Do the read, check and write in one synchronous step, or read the state again "
    + "after the `await`."

/// Finds the functions that run on an actor: the methods of an actor of this file, and functions with an `isolated`
/// parameter.
internal final class ConcurrencyStateSplitVisitor: SyntaxVisitor {
    let index: Lint.Source.Index
    var positions: Swift::Set<AbsolutePosition> = []
    private var actors: [Swift::String: Swift::Set<Swift::String>] = [:]

    init(index: Lint.Source.Index) {
        self.index = index
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: SourceFileSyntax) -> SyntaxVisitorContinueKind {
        let collector = ConcurrencyActorCollector(viewMode: .sourceAccurate)
        collector.walk(node)
        actors = collector.actors
        return .visitChildren
    }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        guard let body = node.body else { return .visitChildren }
        let parameters = node.signature.parameterClause.parameters
        let names = Swift::Set(parameters.map { ($0.secondName ?? $0.firstName).text })
        if let isolated = parameters.first(where: Self.isIsolated) {
            let walker = ConcurrencyStateSplitWalker(properties: [], isolated: (isolated.secondName ?? isolated.firstName).text)
            walker.walk(body)
            positions.formUnion(walker.positions)
            return .visitChildren
        }
        let isStatic = node.modifiers.contains { [.keyword(.static), .keyword(.class), .keyword(.nonisolated)].contains($0.name.tokenKind) }
        guard !isStatic, let owner = Self.owner(of: Syntax(node)), let properties = actors[owner] else { return .visitChildren }
        let walker = ConcurrencyStateSplitWalker(properties: properties.subtracting(names), isolated: nil)
        walker.walk(body)
        positions.formUnion(walker.positions)
        return .visitChildren
    }

    private static func isIsolated(_ parameter: FunctionParameterSyntax) -> Swift::Bool {
        guard let attributed = parameter.type.as(AttributedTypeSyntax.self) else { return false }
        return attributed.specifiers.contains { $0.trimmedDescription == "isolated" }
    }

    /// The name of the type or extended type whose member block holds the declaration directly.
    private static func owner(of node: Syntax) -> Swift::String? {
        guard let block = node.parent?.parent?.parent?.as(MemberBlockSyntax.self) else { return nil }
        if let actor = block.parent?.as(ActorDeclSyntax.self) { return actor.name.text }
        if let extensionDecl = block.parent?.as(ExtensionDeclSyntax.self) { return concurrencyLeafName(extensionDecl.extendedType) }
        return nil
    }
}

/// The stored instance `var`s of each actor of a file.
internal final class ConcurrencyActorCollector: SyntaxVisitor {
    var actors: [Swift::String: Swift::Set<Swift::String>] = [:]

    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
        var names: Swift::Set<Swift::String> = []
        for member in node.memberBlock.members {
            guard let declaration = member.decl.as(VariableDeclSyntax.self),
                declaration.bindingSpecifier.tokenKind == .keyword(.var),
                !declaration.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) })
            else { continue }
            for binding in declaration.bindings {
                guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { continue }
                if let accessors = binding.accessorBlock?.accessors {
                    guard case .accessors(let list) = accessors,
                        list.allSatisfy({ ["willSet", "didSet"].contains($0.accessorSpecifier.text) })
                    else { continue }
                }
                names.insert(name)
            }
        }
        actors[node.name.text] = names
        return .visitChildren
    }
}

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
            if !reads.isEmpty { reads[reads.count - 1].formUnion(copied) }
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
        if !reads.isEmpty { reads[reads.count - 1].insert(name) }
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
