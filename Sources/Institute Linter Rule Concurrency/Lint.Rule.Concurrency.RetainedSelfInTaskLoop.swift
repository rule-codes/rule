public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// A long-lived task loop over weak self rebinds it per iteration (rule-codes/issues#16). A strong rebinding of
    /// `self` before a `for await` or `while` loop holds the object for as long as the loop runs, so it never
    /// deinitialises and its `deinit` never cancels the task.
    public static let `retained self in task loop` = Lint.Rule(
        id: "retained self in task loop",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "retained self in task loop guard before loop",
                source: "func f() { task = Task { [weak self] in\nguard let self else { return }\n"
                    + "for await value in stream { self.apply(value) } } }",
                path: "Sources/Concurrency Consumer/Subscription.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "retained self in task loop rebinding per iteration",
                source: "func f() { task = Task { [weak self] in\n"
                    + "for await value in stream { guard let self else { return }; self.apply(value) } } }",
                path: "Sources/Concurrency Consumer/Subscription.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = ConcurrencyRetainedSelfInTaskLoopVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
            return visitor.positions.map { position in
                concurrencyRecord(
                    position,
                    in: source,
                    severity: severity,
                    identifier: "retained self in task loop",
                    message: concurrencyRetainedSelfInTaskLoopMessage
                )
            }
        }
    )
}

internal let concurrencyRetainedSelfInTaskLoopMessage: Swift::String =
    "[retained self in task loop]: this strong `self` lives as long as the loop after it, which for a stream is "
    + "forever: the object never deinitialises and its `deinit` never cancels the task, so `[weak self]` does "
    + "nothing. Rebind `self` inside the loop body (`for await value in stream { guard let self else { return } … }`)."

internal final class ConcurrencyRetainedSelfInTaskLoopVisitor: SyntaxVisitor {
    var positions: [AbsolutePosition] = []

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard Self.startsTask(node), let closure = node.trailingClosure ?? node.arguments.last?.expression.as(ClosureExprSyntax.self),
            Self.capturesWeakSelf(closure)
        else { return .visitChildren }
        positions.append(contentsOf: Self.retained(in: closure.statements))
        return .visitChildren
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

    /// The strong rebindings of `self` in `statements` that a loop follows in the same scope.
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
