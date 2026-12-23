#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `retained self in task loop` = Lint.Rule(.`retained self in task loop`, suppression: .next) { source in
            ConcurrencyRetainedSelfInTaskLoop.positions(in: source.tree).map { Lint.Rule.Site(at: $0) }
        }
    }

    internal enum ConcurrencyRetainedSelfInTaskLoop {
    }

    extension ConcurrencyRetainedSelfInTaskLoop {
        static func positions(in tree: SourceFileSyntax) -> [AbsolutePosition] {
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree).flatMap { node -> [AbsolutePosition] in
                guard startsTask(node),
                    let closure = node.trailingClosure ?? node.arguments.last?.expression.as(ClosureExprSyntax.self),
                    capturesWeakSelf(closure)
                else { return [] }
                return retained(in: closure.statements)
            }
        }

        private static func startsTask(_ call: FunctionCallExprSyntax) -> Swift::Bool {
            if concurrencyIsTaskType(call.calledExpression) { return true }
            guard let member = call.calledExpression.as(MemberAccessExprSyntax.self), let base = member.base else { return false }
            return ["immediate", "detached"].contains(member.declName.baseName.text) && concurrencyIsTaskType(base)
        }

        private static func capturesWeakSelf(_ closure: ClosureExprSyntax) -> Swift::Bool {
            closure.signature?.capture?.items.contains { item in
                item.specifier?.specifier.tokenKind == .keyword(.weak) && item.name.text == "self" && item.initializer == nil
            } ?? false
        }

        private static func retained(in statements: CodeBlockItemListSyntax) -> [AbsolutePosition] {
            var rebinding: AbsolutePosition?
            var found: [AbsolutePosition] = []
            for statement in statements {
                let item = statement.item
                if let rebound = rebinding, isLoop(item) {
                    found.append(rebound)
                    rebinding = nil
                    continue
                }
                if let guardStatement = item.as(GuardStmtSyntax.self), rebindsSelf(guardStatement.conditions) {
                    rebinding = rebinding ?? guardStatement.positionAfterSkippingLeadingTrivia
                    continue
                }
                if let declaration = item.as(VariableDeclSyntax.self),
                    declaration.bindings.contains(where: { $0.initializer?.value.trimmedDescription == "self" })
                {
                    rebinding = rebinding ?? declaration.positionAfterSkippingLeadingTrivia
                    continue
                }
                if let ifExpression = Self.ifExpression(item), rebindsSelf(ifExpression.conditions),
                    ifExpression.body.statements.contains(where: { isLoop($0.item) })
                {
                    found.append(ifExpression.positionAfterSkippingLeadingTrivia)
                }
            }
            return found
        }

        private static func ifExpression(_ item: CodeBlockItemSyntax.Item) -> IfExprSyntax? {
            if let expression = item.as(IfExprSyntax.self) { return expression }
            return item.as(ExpressionStmtSyntax.self)?.expression.as(IfExprSyntax.self)
        }

        private static func rebindsSelf(_ conditions: ConditionElementListSyntax) -> Swift::Bool {
            conditions.contains { element in
                guard case .optionalBinding(let binding) = element.condition else { return false }
                if binding.initializer == nil { return binding.pattern.trimmedDescription == "self" }
                return binding.initializer?.value.trimmedDescription == "self"
            }
        }

        private static func isLoop(_ item: CodeBlockItemSyntax.Item) -> Swift::Bool {
            if let loop = item.as(ForStmtSyntax.self) { return loop.awaitKeyword != nil }
            return item.is(WhileStmtSyntax.self) || item.is(RepeatStmtSyntax.self)
        }
    }
#endif
