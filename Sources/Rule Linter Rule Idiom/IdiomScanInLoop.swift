#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `scan in loop` = Lint.Rule(.`scan in loop`) { source in
            IdiomScanInLoop.scans(in: source.tree).map { Lint.Rule.Site($0) }
        }
    }

    internal enum IdiomScanInLoop {
    }

    private func idiomDeclaredNames(in root: some SyntaxProtocol) -> Swift::Set<Swift::String> {
        var names: Swift::Set<Swift::String> = []
        Lint.Syntax.walk(in: root) { node in
            if let node = node.as(IdentifierPatternSyntax.self) {
                names.insert(node.identifier.text)
            } else if let node = node.as(ClosureShorthandParameterSyntax.self) {
                names.insert(node.name.text)
            } else if let node = node.as(ClosureParameterSyntax.self) {
                names.insert((node.secondName ?? node.firstName).text)
            }
            return .visitChildren
        }
        return names
    }

    private func idiomFixedBindings(in root: Syntax) -> Swift::Set<Swift::String> {
        var names: Swift::Set<Swift::String> = []
        Lint.Syntax.walk(in: root) { node in
            if node.is(CodeBlockSyntax.self) || node.is(ClosureExprSyntax.self) || node.is(AccessorBlockSyntax.self) {
                return .skipChildren
            }
            guard let node = node.as(VariableDeclSyntax.self) else { return .visitChildren }
            guard node.bindingSpecifier.tokenKind == .keyword(.let) else { return .skipChildren }
            for binding in node.bindings {
                if let pattern = binding.pattern.as(IdentifierPatternSyntax.self), let value = binding.initializer?.value,
                    value.is(ArrayExprSyntax.self) || value.is(DictionaryExprSyntax.self)
                {
                    names.insert(pattern.identifier.text)
                }
            }
            return .skipChildren
        }
        return names
    }

    private func idiomLiteralBindings(in root: Syntax) -> Swift::Set<Swift::String> {
        var names: Swift::Set<Swift::String> = []
        for node in Lint.Syntax.collect(PatternBindingSyntax.self, in: root) {
            if let pattern = node.pattern.as(IdentifierPatternSyntax.self), let value = node.initializer?.value,
                value.is(ArrayExprSyntax.self) || value.is(DictionaryExprSyntax.self)
                    || value.trimmedDescription.contains(".fetch.all(")
            {
                names.insert(pattern.identifier.text)
            }
        }
        return names
    }

    extension IdiomScanInLoop {
        static let searching: Swift::Set<Swift::String> = ["filter", "first", "last", "contains", "firstIndex", "lastIndex"]

        static let iterating: Swift::Set<Swift::String> = [
            "map", "compactMap", "flatMap", "forEach", "filter", "first", "last", "contains", "firstIndex", "lastIndex",
            "allSatisfy", "reduce", "sorted", "sort", "min", "max", "partition", "removeAll",
        ]

        static func scans(in tree: SourceFileSyntax) -> [Syntax] {
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree).compactMap { node in
                guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
                    Self.searching.contains(member.declName.baseName.text),
                    Self.searches(node),
                    let receiver = member.base,
                    let context = Self.loop(around: Syntax(node)),
                    let root = Self.root(of: receiver),
                    Self.outside(root, of: context, at: Syntax(node))
                else { return nil }
                return Syntax(member.declName.baseName)
            }
        }

        private static func searches(_ call: FunctionCallExprSyntax) -> Swift::Bool {
            call.trailingClosure != nil || call.arguments.contains { $0.expression.is(ClosureExprSyntax.self) }
        }

        private static func loop(around node: Syntax) -> Syntax? {
            var current = node
            while let parent = current.parent {
                if Lint.Scope.Declaration.isCallable(parent) { return nil }
                if let body = parent.as(CodeBlockSyntax.self),
                    body.parent?.as(ForStmtSyntax.self).map({ !fixed($0.sequence) }) == true
                        || body.parent?.is(WhileStmtSyntax.self) == true || body.parent?.is(RepeatStmtSyntax.self) == true
                {
                    return body.parent
                }
                if let closure = parent.as(ClosureExprSyntax.self), iterates(closure) {
                    return Syntax(closure)
                }
                current = parent
            }
            return nil
        }

        private static func iterates(_ closure: ClosureExprSyntax) -> Swift::Bool {
            let call: FunctionCallExprSyntax? =
                if let direct = closure.parent?.as(FunctionCallExprSyntax.self) {
                    direct
                } else if let argument = closure.parent?.as(LabeledExprSyntax.self) {
                    argument.parent?.parent?.as(FunctionCallExprSyntax.self)
                } else {
                    nil
                }
            guard let call, let member = call.calledExpression.as(MemberAccessExprSyntax.self) else { return false }
            return iterating.contains(member.declName.baseName.text) && !(member.base.map(fixed) ?? false)
                && !defaulted(call)
        }

        private static func fixed(_ sequence: ExprSyntax) -> Swift::Bool {
            if sequence.is(ArrayExprSyntax.self) { return true }
            guard let member = sequence.as(MemberAccessExprSyntax.self) else { return false }
            if member.declName.baseName.text == "lazy", let base = member.base { return fixed(base) }
            return member.declName.baseName.text == "allCases"
        }

        private static func defaulted(_ call: FunctionCallExprSyntax) -> Swift::Bool {
            var current = Syntax(call)
            while let parent = current.parent, parent.is(TryExprSyntax.self) || parent.is(AwaitExprSyntax.self) {
                current = parent
            }
            guard let list = current.parent?.as(ExprListSyntax.self),
                let index = list.firstIndex(where: { Syntax($0) == current })
            else { return false }
            let next = list.index(after: index)
            guard next != list.endIndex else { return false }
            return list[next].as(BinaryOperatorExprSyntax.self)?.operator.text == "??"
        }

        private static func root(of receiver: ExprSyntax) -> Swift::String? {
            var current = receiver
            while true {
                if let member = current.as(MemberAccessExprSyntax.self) {
                    guard let base = member.base else { return nil }
                    if let reference = base.as(DeclReferenceExprSyntax.self), reference.baseName.text == "self" {
                        return member.declName.baseName.text
                    }
                    current = base
                } else if let call = current.as(FunctionCallExprSyntax.self), call.arguments.isEmpty,
                    call.trailingClosure == nil
                {
                    current = call.calledExpression
                } else if current.is(FunctionCallExprSyntax.self) || current.is(SubscriptCallExprSyntax.self) {
                    return nil
                } else if let optional = current.as(OptionalChainingExprSyntax.self) {
                    current = optional.expression
                } else if let forced = current.as(ForceUnwrapExprSyntax.self) {
                    current = forced.expression
                } else if let tuple = current.as(TupleExprSyntax.self), tuple.elements.count == 1, let only = tuple.elements.first {
                    current = only.expression
                } else if let reference = current.as(DeclReferenceExprSyntax.self) {
                    let name = reference.baseName.text
                    guard let first = name.first, !first.isUppercase, first != "$" else { return nil }
                    return name
                } else {
                    return nil
                }
            }
        }

        private static func outside(_ name: Swift::String, of context: Syntax, at node: Syntax) -> Swift::Bool {
            if idiomDeclaredNames(in: context).contains(name) { return false }
            var enclosing = context.parent.flatMap { loop(around: $0) }
            while let each = enclosing {
                if elements(of: each).contains(name) { return false }
                enclosing = each.parent.flatMap { loop(around: $0) }
            }
            if idiomFixedBindings(in: context.root).contains(name) { return false }
            guard let function = function(around: context) else { return true }
            return !idiomLiteralBindings(in: function).contains(name)
        }

        private static func elements(of loop: Syntax) -> Swift::Set<Swift::String> {
            var found: Swift::Set<Swift::String> = []
            if let statement = loop.as(ForStmtSyntax.self) {
                found = idiomDeclaredNames(in: statement.pattern)
            } else if let closure = loop.as(ClosureExprSyntax.self), let signature = closure.signature {
                found = idiomDeclaredNames(in: signature)
            }
            if loop.is(ClosureExprSyntax.self) { found.insert("$0") }
            return found
        }

        private static func function(around node: Syntax) -> Syntax? {
            var current = node.parent
            while let candidate = current {
                if candidate.is(FunctionDeclSyntax.self) || candidate.is(InitializerDeclSyntax.self)
                    || candidate.is(AccessorDeclSyntax.self)
                {
                    return candidate
                }
                current = candidate.parent
            }
            return nil
        }
    }
#endif
