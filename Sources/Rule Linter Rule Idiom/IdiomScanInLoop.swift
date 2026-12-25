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
                    !Self.keyless(node),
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

        private static func keyless(_ search: FunctionCallExprSyntax) -> Swift::Bool {
            let argument = search.arguments.lazy.compactMap { $0.expression.as(ClosureExprSyntax.self) }.first
            guard let closure = search.trailingClosure ?? argument, closure.statements.count == 1,
                let item = closure.statements.first?.item,
                let body = item.as(ReturnStmtSyntax.self)?.expression ?? item.as(ExprSyntax.self)
            else { return false }
            let elements = closure.signature.map { idiomDeclaredNames(in: $0) } ?? ["$0", "$1"]
            let terms = Self.terms(of: body)
            let equates = terms.joined().contains { ["==", "!=", "===", "!=="].contains(Self.operator(of: $0)) }
            return !equates && terms.contains { compares($0, elements: elements) }
        }

        private static func terms(of expression: ExprSyntax) -> [[ExprSyntax]] {
            if let negated = expression.as(PrefixOperatorExprSyntax.self) { return terms(of: negated.expression) }
            if let tuple = expression.as(TupleExprSyntax.self), tuple.elements.count == 1, let only = tuple.elements.first {
                return terms(of: only.expression)
            }
            guard let sequence = expression.as(SequenceExprSyntax.self) else { return [[expression]] }
            let parts = Swift::Array(sequence.elements).split { ["&&", "||"].contains(Self.operator(of: $0)) }
            return parts.flatMap { $0.count == 1 ? $0.first.map { terms(of: $0) } ?? [] : [Swift::Array($0)] }
        }

        private static func `operator`(of expression: ExprSyntax) -> Swift::String {
            expression.as(BinaryOperatorExprSyntax.self)?.operator.text ?? ""
        }

        private static func compares(_ term: [ExprSyntax], elements: Swift::Set<Swift::String>) -> Swift::Bool {
            if term.count == 3, ["<", ">", "<=", ">=", "~="].contains(Self.operator(of: term[1])) {
                return between(term[0], term[2], elements: elements)
            }
            guard term.count == 1, let call = term.first?.as(FunctionCallExprSyntax.self),
                let member = call.calledExpression.as(MemberAccessExprSyntax.self), let receiver = member.base
            else { return false }
            if searches(call) { return keyless(call) }
            guard !["contains", "elementsEqual", "isEqual"].contains(member.declName.baseName.text),
                call.arguments.count == 1, let argument = call.arguments.first?.expression
            else { return false }
            return between(receiver, argument, elements: elements)
        }

        private static func between(_ left: ExprSyntax, _ right: ExprSyntax, elements: Swift::Set<Swift::String>) -> Swift::Bool {
            let sides = [left, right].map { references(in: $0) }
            let held = sides.map { !$0.isDisjoint(with: elements) }
            return held[0] != held[1] && sides.allSatisfy { !$0.isEmpty }
        }

        private static func references(in expression: ExprSyntax) -> Swift::Set<Swift::String> {
            Swift::Set(
                Lint.Syntax.collect(DeclReferenceExprSyntax.self, in: expression).compactMap { reference in
                    if reference.parent?.as(MemberAccessExprSyntax.self)?.declName.id == reference.id { return nil }
                    return reference.baseName.text
                }
            )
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
