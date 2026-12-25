#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `discarded task` = Lint.Rule(.`discarded task`, suppression: .next) { source in
            guard concurrencyIsSourceFile(source.address),
                !concurrencyIsExecutable(source.path, tree: source.tree, index: source.index)
            else { return [] }
            return ConcurrencyDiscardedTask.findings(in: source.tree).map { finding in
                Lint.Rule.Site(at: finding.position, case: finding.wakesWaiters ? "wake" : "discarded")
            }
        }
    }

    internal func concurrencyIsExecutable(_ file: Path::Path, tree: SourceFileSyntax, index: Lint.Source.Index) -> Swift::Bool {
        let path = file.portable
        let components = path.split(separator: "/", omittingEmptySubsequences: true)
        if components.last == "main.swift" { return true }
        if tree.statements.contains(where: { statement in
            statement.item.asProtocol((any WithAttributesSyntax).self)?.attributes.contains { element in
                element.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "main"
            } ?? false
        }) {
            return true
        }
        guard let sources = components.lastIndex(of: "Sources"), sources + 2 < components.count else { return false }
        let target = components[...(sources + 1)].joined(separator: "/")
        return index.imports.keys.contains { $0.portable.hasSuffix(target + "/main.swift") }
    }

    internal enum ConcurrencyDiscardedTask {
        struct Finding {
            let position: AbsolutePosition
            let wakesWaiters: Swift::Bool
        }

        static func findings(in tree: SourceFileSyntax) -> [Finding] {
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree, where: startsTask).compactMap { node in
                if let item = node.parent?.as(CodeBlockItemSyntax.self) {
                    guard let (discarded, wakes) = Self.discarded(item), discarded else { return nil }
                    return Finding(position: node.positionAfterSkippingLeadingTrivia, wakesWaiters: wakes)
                }
                guard let assignment = node.parent?.as(ExprListSyntax.self)?.parent?.as(SequenceExprSyntax.self),
                    let (target, compound, value) = concurrencyAssignment(assignment),
                    !compound, target.is(DiscardAssignmentExprSyntax.self), value.count == 1
                else { return nil }
                return Finding(position: assignment.positionAfterSkippingLeadingTrivia, wakesWaiters: Self.wakes(Syntax(assignment)))
            }
        }

        private static func startsTask(_ call: FunctionCallExprSyntax) -> Swift::Bool {
            if concurrencyIsTaskType(call.calledExpression) { return true }
            guard let member = call.calledExpression.as(MemberAccessExprSyntax.self), let base = member.base else { return false }
            return member.declName.baseName.text == "immediate" && concurrencyIsTaskType(base)
        }

        private static func discarded(_ item: CodeBlockItemSyntax) -> (Swift::Bool, Swift::Bool)? {
            let wakes = Self.wakes(Syntax(item))
            guard let list = item.parent?.as(CodeBlockItemListSyntax.self), list.count == 1 else { return (true, wakes) }
            let container = list.parent
            if let closure = container?.as(ClosureExprSyntax.self) {
                return (Self.label(of: closure) == "onCancel", wakes)
            }
            if let body = container?.as(CodeBlockSyntax.self) {
                if let function = body.parent?.as(FunctionDeclSyntax.self) {
                    guard let returned = function.signature.returnClause?.type else { return (true, wakes) }
                    return (["Void", "()"].contains(returned.trimmedDescription), wakes)
                }
                if body.parent?.is(AccessorDeclSyntax.self) == true { return (false, wakes) }
                return (true, wakes)
            }
            if container?.is(AccessorBlockSyntax.self) == true { return (false, wakes) }
            return (true, wakes)
        }

        private static func label(of closure: ClosureExprSyntax) -> Swift::String? {
            if let argument = closure.parent?.as(LabeledExprSyntax.self) { return argument.label?.text }
            if let trailing = closure.parent?.as(MultipleTrailingClosureElementSyntax.self) { return trailing.label.text }
            return nil
        }

        private static func wakes(_ node: Syntax) -> Swift::Bool {
            var current = node.parent
            while let candidate = current {
                if candidate.is(DeinitializerDeclSyntax.self) { return true }
                if let closure = candidate.as(ClosureExprSyntax.self), label(of: closure) == "onCancel" { return true }
                if candidate.is(FunctionDeclSyntax.self) { return false }
                current = candidate.parent
            }
            return false
        }
    }
#endif
