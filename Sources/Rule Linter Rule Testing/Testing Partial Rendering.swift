#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum `Testing Partial Rendering` {
    }

    extension `Testing Partial Rendering` {
        private static let pieces: Swift::Set<Swift::String> = ["contains", "hasPrefix", "hasSuffix"]

        private static let texts: Swift::Set<Swift::String> = ["html", "sql", "css", "svg", "xml", "markup", "rendered"]

        static func found(in tree: some SyntaxProtocol) -> [(position: AbsolutePosition, name: Swift::String)] {
            var found: [(position: AbsolutePosition, name: Swift::String)] = []
            for function in Lint.Syntax.collect(FunctionDeclSyntax.self, in: tree) {
                guard let body = function.body else { continue }
                var bindings: [Swift::String: ExprSyntax] = [:]
                for binding in Lint.Syntax.collect(PatternBindingSyntax.self, in: body) {
                    guard let pattern = binding.pattern.as(IdentifierPatternSyntax.self), let value = binding.initializer?.value
                    else { continue }
                    bindings[pattern.identifier.text] = value
                }
                let calls = Lint.Syntax.collect(FunctionCallExprSyntax.self, in: body)
                let marked = Swift::Set(calls.compactMap(markedText))
                for call in calls {
                    guard let member = call.calledExpression.as(MemberAccessExprSyntax.self),
                        pieces.contains(member.declName.baseName.text), call.arguments.count == 1,
                        call.arguments.first?.label == nil, let base = member.base,
                        enclosing(Syntax(call)) == function.id, isExpected(Syntax(call)),
                        marked.contains(base.trimmedDescription) || isRendered(base, bindings: bindings, depth: 0)
                    else { continue }
                    found.append(
                        (member.declName.positionAfterSkippingLeadingTrivia, member.declName.baseName.text)
                    )
                }
            }
            return found
        }

        private static func markedText(_ call: FunctionCallExprSyntax) -> Swift::String? {
            guard let member = call.calledExpression.as(MemberAccessExprSyntax.self), let base = member.base,
                pieces.contains(member.declName.baseName.text), call.arguments.count == 1,
                let literal = call.arguments.first?.expression.as(StringLiteralExprSyntax.self),
                literal.segments.trimmedDescription.contains(/<[a-zA-Z\/!]/)
            else { return nil }
            let named = base.as(MemberAccessExprSyntax.self)?.declName.baseName.text ?? base.trimmedDescription
            return ["message", "error", "reason"].contains(named) ? nil : base.trimmedDescription
        }

        private static func enclosing(_ node: Syntax) -> SyntaxIdentifier? {
            var current = node.parent
            while let candidate = current {
                if candidate.is(FunctionDeclSyntax.self) { return candidate.id }
                current = candidate.parent
            }
            return nil
        }

        private static func isExpected(_ node: Syntax) -> Swift::Bool {
            var current = node.parent
            while let candidate = current, !candidate.is(CodeBlockItemSyntax.self) {
                if let macro = candidate.asProtocol((any FreestandingMacroExpansionSyntax).self) {
                    return ["expect", "require"].contains(macro.macroName.text)
                }
                current = candidate.parent
            }
            return false
        }

        private static func isRendered(_ expression: ExprSyntax, bindings: [Swift::String: ExprSyntax], depth: Swift::Int) -> Swift::Bool {
            guard depth < 8 else { return false }
            func rendered(_ inner: ExprSyntax) -> Swift::Bool { isRendered(inner, bindings: bindings, depth: depth + 1) }
            if let node = expression.as(TryExprSyntax.self) { return rendered(node.expression) }
            if let node = expression.as(AwaitExprSyntax.self) { return rendered(node.expression) }
            if let node = expression.as(ForceUnwrapExprSyntax.self) { return rendered(node.expression) }
            if let node = expression.as(OptionalChainingExprSyntax.self) { return rendered(node.expression) }
            if let node = expression.as(TupleExprSyntax.self), node.elements.count == 1, let only = node.elements.first {
                return rendered(only.expression)
            }
            if let node = expression.as(MacroExpansionExprSyntax.self), node.macroName.text == "require",
                let first = node.arguments.first
            {
                return rendered(first.expression)
            }
            if let node = expression.as(DeclReferenceExprSyntax.self) {
                return bindings[node.baseName.text].map(rendered) ?? texts.contains(node.baseName.text)
            }
            if let node = expression.as(MemberAccessExprSyntax.self) {
                return texts.contains(node.declName.baseName.text) || node.base.map(rendered) ?? false
            }
            guard let node = expression.as(FunctionCallExprSyntax.self) else { return false }
            if let names = TestingUntimedTestSignal.chain(node.calledExpression), let name = names.last {
                if name.lowercased().hasPrefix("render") { return true }
                if name == "String", let first = node.arguments.first {
                    guard first.label != nil else { return !first.expression.is(StringLiteralExprSyntax.self) }
                    return first.label?.text == "decoding" && rendered(first.expression)
                }
                if name == "init" || name == "Array", let first = node.arguments.first { return rendered(first.expression) }
            }
            guard let member = node.calledExpression.as(MemberAccessExprSyntax.self), let base = member.base else { return false }
            return rendered(base)
        }
    }
#endif
