#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `reduced fetch` = Lint.Rule(.`reduced fetch`) { source in
            ReducedFetchVisitor(module: Lint.SQL.Module.of(source), in: source.tree).reducers.map { Site($0) }
        }
    }

    internal struct ReducedFetchVisitor {
        var reducers: [Syntax] = []
        private var seen: Swift::Set<AbsolutePosition> = []
        let module: Lint.SQL.Module
        let returning: Swift::Bool

        init(module: Lint.SQL.Module = Lint.SQL.Module(), returning: Swift::Bool = false, in tree: some SyntaxProtocol) {
            self.module = module
            self.returning = returning
            for node in Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree) {
                visit(node)
            }
        }
    }

    extension ReducedFetchVisitor {

        private mutating func visit(_ node: FunctionCallExprSyntax) {
            if returning {
                guard Lint.SQL.Read.isReturningFetchAll(node) else { return }
            } else {
                guard Lint.SQL.Read.isFetchAll(node) || module.helper(node)?.returnsRows == true else { return }
            }
            var (top, reducer) = Lint.SQL.Read.carried(ExprSyntax(node), shaping: returning)
            while returning, reducer == nil, let call = Self.wrapper(of: top) {
                (top, reducer) = Lint.SQL.Read.carried(ExprSyntax(call), shaping: true)
            }
            if let reducer {
                note(Syntax(reducer))
            } else if let filter = Lint.SQL.Read.loopFilter(over: top) {
                note(Syntax(filter.whereKeyword))
            } else if returning, let grouping = Self.grouping(top) {
                if let body = Lint.SQL.Read.body(around: top), Self.nests(grouping, in: body) { return }
                note(top)
            } else if let name = Lint.SQL.Read.bound(top), let body = Lint.SQL.Read.body(around: top) {
                uses(of: name, in: body, after: top.endPosition)
            }
        }

        private mutating func uses(of name: Swift::String, in body: Syntax, after position: AbsolutePosition) {
            var reductions: [Syntax] = []
            var whole = false
            for reference in ReferenceFinder.references(named: name, after: position, in: body) {
                let (top, reducer) = Lint.SQL.Read.carried(ExprSyntax(reference), shaping: returning)
                if let reducer {
                    reductions.append(Syntax(reducer))
                } else if let filter = Lint.SQL.Read.loopFilter(over: top) {
                    reductions.append(Syntax(filter.whereKeyword))
                } else if let grouping = Self.grouping(top), !Self.nests(grouping, in: body) {
                    reductions.append(top)
                } else {
                    whole = true
                    if returning, let next = Lint.SQL.Read.bound(top) { uses(of: next, in: body, after: top.endPosition) }
                }
            }
            for reduction in reductions where !(whole && Self.looks(reduction)) { note(reduction) }
        }

        private static func looks(_ reduction: Syntax) -> Swift::Bool {
            guard let token = reduction.as(TokenSyntax.self), ["count", "first", "last", "isEmpty"].contains(token.text),
                let member = token.parent?.parent?.as(MemberAccessExprSyntax.self)
            else { return false }
            return member.parent?.as(FunctionCallExprSyntax.self)?.calledExpression.as(MemberAccessExprSyntax.self) != member
        }

        private mutating func note(_ node: Syntax) {
            guard seen.insert(node.positionAfterSkippingLeadingTrivia).inserted else { return }
            reducers.append(node)
        }

        private static func wrapper(of expression: Syntax) -> FunctionCallExprSyntax? {
            guard let item = expression.parent?.as(CodeBlockItemSyntax.self), let list = item.parent?.as(CodeBlockItemListSyntax.self),
                list.count == 1, let closure = list.parent?.as(ClosureExprSyntax.self)
            else { return nil }
            if let call = closure.parent?.as(FunctionCallExprSyntax.self), call.trailingClosure?.id == closure.id {
                return call
            }
            return nil
        }

        private static func grouping(_ expression: Syntax) -> FunctionCallExprSyntax? {
            guard let argument = expression.parent?.as(LabeledExprSyntax.self), argument.label?.text == "grouping",
                let call = argument.parent?.parent?.as(FunctionCallExprSyntax.self),
                Lint.SQL.Read.isDictionary(call.calledExpression)
            else { return nil }
            return call
        }

        private static func nests(_ grouping: FunctionCallExprSyntax, in body: Syntax) -> Swift::Bool {
            guard grouping.arguments.last?.label?.text == "by", grouping.arguments.last?.expression.is(KeyPathExprSyntax.self) == true,
                grouping.trailingClosure == nil, let name = Lint.SQL.Read.bound(Syntax(grouping))
            else { return false }
            let references = ReferenceFinder.references(named: name, after: grouping.endPosition, in: body)
            return !references.isEmpty
                && references.allSatisfy { reference in
                    guard let lookup = reference.parent?.as(SubscriptCallExprSyntax.self), lookup.calledExpression.id == ExprSyntax(reference).id,
                        let key = lookup.arguments.first, key.label == nil
                    else { return false }
                    return key.expression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "id"
                }
        }
    }
#endif
