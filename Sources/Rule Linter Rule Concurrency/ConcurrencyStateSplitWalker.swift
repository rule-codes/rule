#if Command
    import Lint
    import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal final class ConcurrencyStateSplitWalker {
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
        }

        func walk(_ root: some SyntaxProtocol) {
            Lint.Syntax.walk(in: root) { self.descends(into: $0) ? .visitChildren : .skipChildren }
        }

        private func descends(into node: Syntax) -> Swift::Bool {
            if node.is(ClosureExprSyntax.self) || node.is(FunctionDeclSyntax.self) { return false }
            if node.is(AwaitExprSyntax.self) {
                for child in node.children(viewMode: .sourceAccurate) { walk(child) }
                suspend()
                return false
            }
            if let node = node.as(ForStmtSyntax.self) { return descends(into: node) }
            if let node = node.as(VariableDeclSyntax.self) { return descends(into: node) }
            if let node = node.as(InfixOperatorExprSyntax.self) { return descends(into: node) }
            if let node = node.as(SequenceExprSyntax.self) { return descends(into: node) }
            if let node = node.as(SubscriptCallExprSyntax.self) { return descends(into: node) }
            if let node = node.as(MemberAccessExprSyntax.self) { return descends(into: node) }
            if let node = node.as(DeclReferenceExprSyntax.self) { return descends(into: node) }
            return true
        }

        private func descends(into node: ForStmtSyntax) -> Swift::Bool {
            guard node.awaitKeyword != nil else { return true }
            walk(node.sequence)
            suspend()
            walk(node.body)
            return false
        }

        private func descends(into node: VariableDeclSyntax) -> Swift::Bool {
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
            return false
        }

        private func descends(into node: InfixOperatorExprSyntax) -> Swift::Bool {
            if node.operator.is(AssignmentExprSyntax.self) {
                walk(node.rightOperand)
                write(node.leftOperand, compound: false)
                return false
            }
            if let binary = node.operator.as(BinaryOperatorExprSyntax.self), concurrencyIsCompoundAssignment(binary.operator.text) {
                walk(node.rightOperand)
                write(node.leftOperand, compound: true)
                return false
            }
            return true
        }

        private func descends(into node: SequenceExprSyntax) -> Swift::Bool {
            guard let (target, compound, value) = concurrencyAssignment(node) else { return true }
            for element in value { walk(element) }
            write(target, compound: compound)
            return false
        }

        private func descends(into node: SubscriptCallExprSyntax) -> Swift::Bool {
            if property(node.calledExpression) != nil { checkIndex(node) }
            return true
        }

        private func descends(into node: MemberAccessExprSyntax) -> Swift::Bool {
            guard let name = property(ExprSyntax(node)) else { return true }
            read(name)
            return false
        }

        private func descends(into node: DeclReferenceExprSyntax) -> Swift::Bool {
            if let name = property(ExprSyntax(node)) { read(name) }
            return false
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
#endif
