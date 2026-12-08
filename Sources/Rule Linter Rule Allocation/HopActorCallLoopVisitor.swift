public import Lint
public import Rule
internal import SwiftSyntax

extension Lint.Rule {
    public static let `actor call in loop` = Lint.Rule.`actor call in loop`(in: nil)

    public static func `actor call in loop`(
        in repository: Rule::Rule.Repository.Coordinate?
    ) -> Lint.Rule {
        .allocation(
            id: "actor call in loop",
            in: repository,
            controls: { root in
                [
                    .init(
                        id: "actor call in loop for",
                        source: "actor Counter { var n = 0; func bump() { n += 1 } }\nfunc f(_ c: Counter) async { for _ in 0..<10 { await c.bump() } }",
                        path: "\(root)/Sources/Kernel/Counter.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "actor call in loop made here",
                        source: "actor Counter { var n = 0; func bump() { n += 1 } }\nfunc f() async { let c = Counter(); var i = 0; while i < 3 { await c.bump(); await c.bump(); i += 1 } }",
                        path: "\(root)/Sources/Kernel/Made.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "actor call in loop lent",
                        source: "actor Counter { var n = 0; func bump() { n += 1 }; func run(_ k: Int) { for _ in 0..<k { bump() } } }\nfunc f(_ c: Counter) async { await c.run(10) }",
                        path: "\(root)/Sources/Kernel/Lent.swift",
                        expectation: .clean
                    ),
                    .init(
                        id: "actor call in loop stored property",
                        source: "actor Loop { func step() {} }\nstruct Driver { let loop: Loop; func run() async { for _ in 0..<4 { await self.loop.step() } } }",
                        path: "\(root)/Sources/Kernel/Driver.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "actor call in loop property read",
                        source: "actor Counter { var n = 0 }\nfunc f(_ c: Counter) async -> Int { var s = 0; for _ in 0..<4 { s += await c.n }; return s }",
                        path: "\(root)/Sources/Kernel/Read.swift",
                        expectation: .findings(1)
                    ),
                    .init(
                        id: "actor call in loop each its own",
                        source: "actor Counter { func bump() {} }\nfunc f(_ cs: [Counter], _ c: Counter) async { "
                            + "for c in cs { await c.bump() }; for _ in 0..<2 { let d = Counter(); await d.bump() } }",
                        path: "\(root)/Sources/Kernel/Each.swift",
                        expectation: .clean
                    ),
                    .init(
                        id: "actor call in loop child task",
                        source: "actor Counter { func bump() {} }\nfunc f(_ c: Counter) async { await withTaskGroup(of: Void.self) { g in for _ in 0..<4 { g.addTask { await c.bump() } } } }",
                        path: "\(root)/Sources/Kernel/Group.swift",
                        expectation: .clean
                    ),
                    .init(
                        id: "actor call in loop nonisolated",
                        source: "actor Counter { nonisolated func label() async -> String { \"c\" } }\nfunc f(_ c: Counter) async { for _ in 0..<4 { _ = await c.label() } }",
                        path: "\(root)/Sources/Kernel/Label.swift",
                        expectation: .clean
                    ),
                    .init(
                        id: "actor call in loop not an actor",
                        source: "struct Channel { func receive() async -> Int { 0 } }\nfunc f(_ c: Channel) async { for _ in 0..<10 { _ = await c.receive() } }",
                        path: "\(root)/Sources/Kernel/Channel.swift",
                        expectation: .clean
                    ),
                ]
            },
            visitor: { HopActorCallLoopVisitor(source: $0, severity: $1, converter: $2) }
        )
    }
}

@usableFromInline
internal let hopActorCallLoopMessage: Swift::String =
    "[actor call in loop] [rule-codes/Issues#138]: a loop that awaits a method of the same actor hops onto it on "
    + "each pass, and back. Where the passes need nothing between them from another executor, lend the actor to the "
    + "loop instead: one isolated method, or a body that takes `isolated` the actor, makes one hop for all of them."

private final class HopActorCallLoopVisitor: AllocationVisitor {
    private var bound: Swift::Set<Swift::String> = []
    private var exempt: Swift::Set<Swift::String> = []

    init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
        super.init(
            source: source,
            severity: severity,
            converter: converter,
            identifier: "actor call in loop",
            message: hopActorCallLoopMessage
        )
    }

    override func visit(_ node: SourceFileSyntax) -> SyntaxVisitorContinueKind {
        let names = HopActorNameFinder(viewMode: .sourceAccurate)
        names.walk(node)
        exempt = names.exempt
        let bindings = HopActorBindingFinder(actors: names.actors)
        bindings.walk(node)
        bound = bindings.bound
        guard !names.actors.isEmpty, !bound.isEmpty else { return .skipChildren }
        let loops = HopLoopFinder(viewMode: .sourceAccurate)
        loops.walk(node)
        var recorded: Swift::Set<AbsolutePosition> = []
        for loop in loops.loops {
            guard let position = first(in: loop), recorded.insert(position).inserted else { continue }
            record(at: position)
        }
        return .skipChildren
    }
}

extension HopActorCallLoopVisitor {
    /// The first awaited member of a bound actor in the body of `loop`, unless the loop binds that name anew on each
    /// pass.
    private func first(in loop: (pattern: PatternSyntax?, body: CodeBlockSyntax)) -> AbsolutePosition? {
        let local = HopLocalNameFinder(viewMode: .sourceAccurate)
        if let pattern = loop.pattern { local.walk(pattern) }
        local.walk(loop.body)
        let calls = HopAwaitedCallFinder(receivers: bound.subtracting(local.names), exempt: exempt)
        calls.walk(loop.body)
        return calls.first
    }
}

/// The `for`, `while` and `repeat` loops of a file.
private final class HopLoopFinder: SyntaxVisitor {
    var loops: [(pattern: PatternSyntax?, body: CodeBlockSyntax)] = []

    override func visit(_ node: ForStmtSyntax) -> SyntaxVisitorContinueKind {
        loops.append((node.pattern, node.body))
        return .visitChildren
    }

    override func visit(_ node: WhileStmtSyntax) -> SyntaxVisitorContinueKind {
        loops.append((nil, node.body))
        return .visitChildren
    }

    override func visit(_ node: RepeatStmtSyntax) -> SyntaxVisitorContinueKind {
        loops.append((nil, node.body))
        return .visitChildren
    }
}

/// The names a loop binds itself: its pattern and each variable declared in its body.
private final class HopLocalNameFinder: SyntaxVisitor {
    var names: Swift::Set<Swift::String> = []

    override func visit(_ node: IdentifierPatternSyntax) -> SyntaxVisitorContinueKind {
        names.insert(node.identifier.text)
        return .visitChildren
    }

    override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
}

/// The names of the actors a file declares, and the names of their `nonisolated` members.
private final class HopActorNameFinder: SyntaxVisitor {
    var actors: Swift::Set<Swift::String> = []
    var exempt: Swift::Set<Swift::String> = []

    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
        actors.insert(node.name.text)
        for member in node.memberBlock.members {
            let decl = member.decl
            guard let modifiers = decl.asProtocol((any WithModifiersSyntax).self)?.modifiers,
                modifiers.contains(where: { $0.name.tokenKind == .keyword(.nonisolated) })
            else { continue }
            if let function = decl.as(FunctionDeclSyntax.self) {
                exempt.insert(function.name.text)
            } else if let variable = decl.as(VariableDeclSyntax.self) {
                for binding in variable.bindings {
                    if let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text { exempt.insert(name) }
                }
            }
        }
        return .visitChildren
    }
}

/// The names a file binds to one of `actors`: a parameter or a variable of that type, or a variable made by calling it.
private final class HopActorBindingFinder: SyntaxVisitor {
    let actors: Swift::Set<Swift::String>
    var bound: Swift::Set<Swift::String> = []

    init(actors: Swift::Set<Swift::String>) {
        self.actors = actors
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionParameterSyntax) -> SyntaxVisitorContinueKind {
        if names(node.type) { bound.insert((node.secondName ?? node.firstName).text) }
        return .visitChildren
    }

    override func visit(_ node: PatternBindingSyntax) -> SyntaxVisitorContinueKind {
        guard let name = node.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { return .visitChildren }
        if let annotation = node.typeAnnotation, names(annotation.type) {
            bound.insert(name)
        } else if let value = node.initializer?.value, makes(value) {
            bound.insert(name)
        }
        return .visitChildren
    }

    private func names(_ type: TypeSyntax) -> Swift::Bool {
        type.as(IdentifierTypeSyntax.self).map { actors.contains($0.name.text) } ?? false
    }

    private func makes(_ value: ExprSyntax) -> Swift::Bool {
        var expression = value
        while true {
            if let wrapped = expression.as(TryExprSyntax.self) {
                expression = wrapped.expression
            } else if let wrapped = expression.as(AwaitExprSyntax.self) {
                expression = wrapped.expression
            } else {
                break
            }
        }
        guard let call = expression.as(FunctionCallExprSyntax.self),
            let type = call.calledExpression.as(DeclReferenceExprSyntax.self)
        else { return false }
        return actors.contains(type.baseName.text)
    }
}

/// The first `await` in a loop that reads a member of one of `receivers`, by its name or as `self.name`, outside any
/// closure the loop makes; a `nonisolated` member does not count.
private final class HopAwaitedCallFinder: SyntaxVisitor {
    let receivers: Swift::Set<Swift::String>
    let exempt: Swift::Set<Swift::String>
    var first: AbsolutePosition?

    init(receivers: Swift::Set<Swift::String>, exempt: Swift::Set<Swift::String>) {
        self.receivers = receivers
        self.exempt = exempt
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

    override func visit(_ node: AwaitExprSyntax) -> SyntaxVisitorContinueKind {
        guard first == nil else { return .skipChildren }
        var expression = node.expression
        if let wrapped = expression.as(TryExprSyntax.self) { expression = wrapped.expression }
        let member =
            expression.as(FunctionCallExprSyntax.self)?.calledExpression.as(MemberAccessExprSyntax.self)
            ?? expression.as(MemberAccessExprSyntax.self)
        if let member, !exempt.contains(member.declName.baseName.text), let base = member.base, reads(base) {
            first = node.positionAfterSkippingLeadingTrivia
        }
        return .visitChildren
    }
}

extension HopAwaitedCallFinder {
    /// Whether `base` names one of `receivers`: `name` or `self.name`.
    private func reads(_ base: ExprSyntax) -> Swift::Bool {
        if let name = base.as(DeclReferenceExprSyntax.self) { return receivers.contains(name.baseName.text) }
        guard let access = base.as(MemberAccessExprSyntax.self),
            access.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == "self"
        else { return false }
        return receivers.contains(access.declName.baseName.text)
    }
}
