#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `fetched keys` = Lint.Rule(.`fetched keys`) { source in
            FetchedKeysVisitor(in: source.tree).uses.map { Site($0) }
        }
    }

    internal struct FetchedKeysVisitor {
        var uses: [Syntax] = []
        private var seen: Swift::Set<AbsolutePosition> = []

        init(in tree: some SyntaxProtocol) {
            for node in Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree, where: Lint.SQL.Read.isFetchAll) {
                follow(Self.collected(ExprSyntax(node)))
            }
        }
    }

    extension FetchedKeysVisitor {

        static let collecting: Swift::Set<Swift::String> = ["Set", "Array"]

        static let narrowing: Swift::Set<Swift::String> = ["sorted", "prefix", "suffix", "dropFirst", "dropLast"]

        static let adding: Swift::Set<Swift::String> = ["formUnion", "append", "insert"]

        private mutating func follow(_ value: Syntax) {
            if Self.isBound(value) {
                guard seen.insert(value.positionAfterSkippingLeadingTrivia).inserted else { return }
                uses.append(value)
            } else if let name = Lint.SQL.Read.bound(value) ?? Self.kept(value), let body = Lint.SQL.Read.body(around: value) {
                for reference in ReferenceFinder.references(named: name, after: value.endPosition, in: body) { follow(Self.collected(ExprSyntax(reference))) }
            }
        }

        private static func collected(_ expression: ExprSyntax) -> Syntax {
            let (top, reducer) = Lint.SQL.Read.carried(expression)
            if let reducer, narrowing.contains(reducer.text),
                let member = reducer.parent?.parent?.as(MemberAccessExprSyntax.self),
                let call = member.parent?.as(FunctionCallExprSyntax.self), call.calledExpression.id == member.id
            {
                return collected(ExprSyntax(call))
            }
            if let argument = top.parent?.as(LabeledExprSyntax.self), argument.label == nil,
                let call = argument.parent?.parent?.as(FunctionCallExprSyntax.self),
                let name = call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text,
                collecting.contains(name)
            {
                return collected(ExprSyntax(call))
            }
            if let call = running(top) { return collected(ExprSyntax(call)) }
            return top
        }

        private static func running(_ value: Syntax) -> FunctionCallExprSyntax? {
            var statement = value
            if let returned = value.parent?.as(ReturnStmtSyntax.self) { statement = Syntax(returned) }
            guard let item = statement.parent?.as(CodeBlockItemSyntax.self),
                let list = item.parent?.as(CodeBlockItemListSyntax.self),
                let closure = list.parent?.as(ClosureExprSyntax.self),
                item.id == list.last?.id, list.count == 1 || statement.is(ReturnStmtSyntax.self)
            else { return nil }
            if let call = closure.parent?.as(FunctionCallExprSyntax.self), call.trailingClosure?.id == closure.id { return call }
            if let argument = closure.parent?.as(LabeledExprSyntax.self) { return argument.parent?.parent?.as(FunctionCallExprSyntax.self) }
            return nil
        }

        private static func kept(_ value: Syntax) -> Swift::String? {
            if let sequence = value.parent?.as(ExprListSyntax.self), let last = sequence.last, last.id == value.id,
                sequence.count == 3, let name = sequence.first?.as(DeclReferenceExprSyntax.self)?.baseName.text
            {
                let operation = sequence[sequence.index(after: sequence.startIndex)]
                if operation.is(AssignmentExprSyntax.self) { return name }
                if operation.as(BinaryOperatorExprSyntax.self)?.operator.text == "+=" { return name }
                return nil
            }
            if let infix = value.parent?.as(InfixOperatorExprSyntax.self), infix.rightOperand.id == value.id,
                let name = infix.leftOperand.as(DeclReferenceExprSyntax.self)?.baseName.text
            {
                if infix.operator.is(AssignmentExprSyntax.self) { return name }
                if infix.operator.as(BinaryOperatorExprSyntax.self)?.operator.text == "+=" { return name }
                return nil
            }
            guard let argument = value.parent?.as(LabeledExprSyntax.self),
                let call = argument.parent?.parent?.as(FunctionCallExprSyntax.self),
                let member = call.calledExpression.as(MemberAccessExprSyntax.self),
                adding.contains(member.declName.baseName.text)
            else { return nil }
            return member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text
        }

        private static func isBound(_ value: Syntax) -> Swift::Bool {
            guard let argument = value.parent?.as(LabeledExprSyntax.self),
                let call = argument.parent?.parent?.as(FunctionCallExprSyntax.self)
            else { return false }
            let name = call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
            if name == "in" || name == "notIn" || (name == "not" && argument.label?.text == "in") { return true }
            var current = Syntax(call)
            while let parent = current.parent {
                if let query = parent.as(FunctionCallExprSyntax.self), Lint.SQL.Read.isQuery(query) {
                    return current == Syntax(query.calledExpression)
                }
                guard parent.is(MemberAccessExprSyntax.self) || parent.is(FunctionCallExprSyntax.self) else { return false }
                current = parent
            }
            return false
        }
    }
#endif
