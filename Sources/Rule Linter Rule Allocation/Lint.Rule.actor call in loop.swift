#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `actor call in loop` = Lint.Rule(.`actor call in loop`, default: .note) { source in
            allocationSites(in: source, at: hopActorCallLoops)
        }
    }

    private func hopActorCallLoops(_ tree: SourceFileSyntax) -> [AbsolutePosition] {
        let actorDecls = Lint.Syntax.collect(ActorDeclSyntax.self, in: tree)
        let actors = Swift::Set(actorDecls.map(\.name.text))
        let exempt = Swift::Set(actorDecls.flatMap(hopNonisolatedNames))
        let bound = hopBoundNames(in: tree, actors: actors)
        guard !actors.isEmpty, !bound.isEmpty else { return [] }
        var loops: [(pattern: PatternSyntax?, body: CodeBlockSyntax)] = []
        Lint.Syntax.walk(in: tree) { node in
            if let loop = node.as(ForStmtSyntax.self) {
                loops.append((loop.pattern, loop.body))
            } else if let loop = node.as(WhileStmtSyntax.self) {
                loops.append((nil, loop.body))
            } else if let loop = node.as(RepeatStmtSyntax.self) {
                loops.append((nil, loop.body))
            }
            return .visitChildren
        }
        var recorded: Swift::Set<AbsolutePosition> = []
        var positions: [AbsolutePosition] = []
        for loop in loops {
            var local: Swift::Set<Swift::String> = []
            let closures: (Syntax) -> Swift::Bool = { $0.is(ClosureExprSyntax.self) }
            if let pattern = loop.pattern {
                local.formUnion(Lint.Syntax.collect(IdentifierPatternSyntax.self, in: pattern, skipping: closures).map(\.identifier.text))
            }
            local.formUnion(Lint.Syntax.collect(IdentifierPatternSyntax.self, in: loop.body, skipping: closures).map(\.identifier.text))
            let receivers = bound.subtracting(local)
            let call = Lint.Syntax.first(AwaitExprSyntax.self, in: loop.body, skipping: closures) { node in
                hopAwaitsActor(node, receivers: receivers, exempt: exempt)
            }
            guard let position = call?.positionAfterSkippingLeadingTrivia, recorded.insert(position).inserted else { continue }
            positions.append(position)
        }
        return positions
    }

    private func hopNonisolatedNames(_ node: ActorDeclSyntax) -> [Swift::String] {
        var names: [Swift::String] = []
        for member in node.memberBlock.members {
            let decl = member.decl
            guard let modifiers = decl.asProtocol((any WithModifiersSyntax).self)?.modifiers,
                modifiers.contains(where: { $0.name.tokenKind == .keyword(.nonisolated) })
            else { continue }
            if let function = decl.as(FunctionDeclSyntax.self) {
                names.append(function.name.text)
            } else if let variable = decl.as(VariableDeclSyntax.self) {
                for binding in variable.bindings {
                    if let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text { names.append(name) }
                }
            }
        }
        return names
    }

    private func hopBoundNames(in tree: SourceFileSyntax, actors: Swift::Set<Swift::String>) -> Swift::Set<Swift::String> {
        func names(_ type: TypeSyntax) -> Swift::Bool {
            type.as(IdentifierTypeSyntax.self).map { actors.contains($0.name.text) } ?? false
        }
        var bound: Swift::Set<Swift::String> = []
        Lint.Syntax.walk(in: tree) { node in
            if let parameter = node.as(FunctionParameterSyntax.self) {
                if names(parameter.type) { bound.insert((parameter.secondName ?? parameter.firstName).text) }
            } else if let binding = node.as(PatternBindingSyntax.self),
                let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text
            {
                if let annotation = binding.typeAnnotation, names(annotation.type) {
                    bound.insert(name)
                } else if let value = binding.initializer?.value, hopMakes(value, actors: actors) {
                    bound.insert(name)
                }
            }
            return .visitChildren
        }
        return bound
    }

    private func hopMakes(_ value: ExprSyntax, actors: Swift::Set<Swift::String>) -> Swift::Bool {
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

    private func hopAwaitsActor(
        _ node: AwaitExprSyntax,
        receivers: Swift::Set<Swift::String>,
        exempt: Swift::Set<Swift::String>
    ) -> Swift::Bool {
        var expression = node.expression
        if let wrapped = expression.as(TryExprSyntax.self) { expression = wrapped.expression }
        let member =
            expression.as(FunctionCallExprSyntax.self)?.calledExpression.as(MemberAccessExprSyntax.self)
            ?? expression.as(MemberAccessExprSyntax.self)
        guard let member, !exempt.contains(member.declName.baseName.text), let base = member.base else { return false }
        if let name = base.as(DeclReferenceExprSyntax.self) { return receivers.contains(name.baseName.text) }
        guard let access = base.as(MemberAccessExprSyntax.self),
            access.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == "self"
        else { return false }
        return receivers.contains(access.declName.baseName.text)
    }
#endif
