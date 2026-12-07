public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// A lock's body never returns the value it protects (rule-codes/issues#10). Swift 6.4.2 accepts a `withLock` body
    /// that returns the protected non-Sendable reference itself (swiftlang/swift#81274), and the caller then mutates it
    /// outside the lock. The rule fires only where the lock's value type is spelled, in the same file, as a class
    /// without `Sendable` or as `any` of a package protocol that does not refine `Sendable`.
    public static let `lock value escape` = Lint.Rule(
        id: "lock value escape",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "lock value escape shorthand",
                source: "final class Box { var n = 0 }\nfunc leak(_ lock: borrowing Lock<Box>) -> Box { lock.withLock { $0 } }",
                path: "Sources/Concurrency Consumer/Leak.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "lock value escape alias",
                source: "final class Box { var n = 0 }\nstruct S { let state = Mutex<Box>(Box())\n"
                    + "func leak() -> Box { state.withLock { s in let x = s; return x } } }",
                path: "Sources/Concurrency Consumer/Leak.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "lock value escape read",
                source: "final class Box { var n = 0 }\nfunc read(_ lock: borrowing Lock<Box>) -> Int { lock.withLock { $0.n } }",
                path: "Sources/Concurrency Consumer/Read.swift",
                expectation: .clean
            ),
            .init(
                id: "lock value escape swap",
                source: "final class Box { var n = 0 }\nfunc swap(_ lock: borrowing Lock<Box>) -> Box "
                    + "{ lock.withLock { s in let old = s; s = Box(); return old } }",
                path: "Sources/Concurrency Consumer/Swap.swift",
                expectation: .clean
            ),
            .init(
                id: "lock value escape sendable value",
                source: "final class Box: Sendable { let n = 0 }\nfunc get(_ lock: borrowing Lock<Box>) -> Box { lock.withLock { $0 } }",
                path: "Sources/Concurrency Consumer/Get.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let declarations = ConcurrencyLockDeclarationCollector(viewMode: .sourceAccurate)
            declarations.walk(source.tree)
            let visitor = ConcurrencyLockValueEscapeVisitor(
                locks: declarations.locks,
                classes: declarations.classes,
                index: source.index
            )
            visitor.walk(source.tree)
            return visitor.escapes.map { position in
                concurrencyRecord(
                    position,
                    in: source,
                    severity: severity,
                    identifier: "lock value escape",
                    message: concurrencyLockValueEscapeMessage
                )
            }
        }
    )
}

internal let concurrencyLockValueEscapeMessage: Swift::String =
    "[lock value escape]: this lock body returns the non-Sendable value the lock protects, so the caller uses it "
    + "outside the lock: a data race the compiler does not report (swiftlang/swift#81274). Return a value read from "
    + "it, or a fresh value; to take the value out, swap it (`let old = s; s = Box(); return old`)."

/// The lock declarations of a file, by name, with the value type each is spelled with, and the classes the file
/// declares, with whether each conforms to `Sendable` where it is declared.
internal final class ConcurrencyLockDeclarationCollector: SyntaxVisitor {
    var locks: [Swift::String: TypeSyntax] = [:]
    var classes: [Swift::String: Swift::Bool] = [:]

    private static let lockNames: Swift::Set<Swift::String> = ["Lock", "Mutex"]

    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        let sendable =
            node.inheritanceClause?.inheritedTypes.contains { inherited in
                concurrencyLeafName(inherited.type) == "Sendable"
            } ?? false
        classes[node.name.text] = (classes[node.name.text] ?? false) || sendable
        return .visitChildren
    }

    override func visit(_ node: PatternBindingSyntax) -> SyntaxVisitorContinueKind {
        guard let name = node.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { return .visitChildren }
        if let type = node.typeAnnotation?.type, let value = Self.value(of: type) {
            locks[name] = value
        } else if let call = node.initializer?.value.as(FunctionCallExprSyntax.self), let value = Self.value(of: call) {
            locks[name] = value
        }
        return .visitChildren
    }

    override func visit(_ node: FunctionParameterSyntax) -> SyntaxVisitorContinueKind {
        let name = (node.secondName ?? node.firstName).text
        if let value = Self.value(of: node.type) { locks[name] = value }
        return .visitChildren
    }

    private static func value(of type: TypeSyntax) -> TypeSyntax? {
        guard let leaf = concurrencyLeafName(type), lockNames.contains(leaf) else { return nil }
        return concurrencyGenericArguments(type).first
    }

    private static func value(of call: FunctionCallExprSyntax) -> TypeSyntax? {
        let callee = call.calledExpression
        let generic: GenericSpecializationExprSyntax? = callee.as(GenericSpecializationExprSyntax.self)
        let base = generic?.expression ?? callee
        let name =
            base.as(DeclReferenceExprSyntax.self)?.baseName.text
            ?? base.as(MemberAccessExprSyntax.self)?.declName.baseName.text
        guard let name, lockNames.contains(name) else { return nil }
        if let generic, let first = generic.genericArgumentClause.arguments.first, case .type(let type) = first.argument {
            return type
        }
        guard call.arguments.count == 1, let argument = call.arguments.first, argument.label == nil,
            let constructed = argument.expression.as(FunctionCallExprSyntax.self)?.calledExpression
                .as(DeclReferenceExprSyntax.self)
        else { return nil }
        return TypeSyntax(IdentifierTypeSyntax(name: .identifier(constructed.baseName.text)))
    }
}

internal final class ConcurrencyLockValueEscapeVisitor: SyntaxVisitor {
    let locks: [Swift::String: TypeSyntax]
    let classes: [Swift::String: Swift::Bool]
    let index: Lint.Source.Index
    var escapes: [AbsolutePosition] = []

    init(locks: [Swift::String: TypeSyntax], classes: [Swift::String: Swift::Bool], index: Lint.Source.Index) {
        self.locks = locks
        self.classes = classes
        self.index = index
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
            ["withLock", "withLockUnchecked"].contains(member.declName.baseName.text),
            let base = member.base,
            let name = Self.name(of: base),
            let value = locks[name],
            isUnprotected(value),
            let closure = node.trailingClosure ?? node.arguments.last?.expression.as(ClosureExprSyntax.self)
        else { return .visitChildren }
        escapes.append(contentsOf: Self.escapes(in: closure))
        return .visitChildren
    }

    private static func name(of base: ExprSyntax) -> Swift::String? {
        if let reference = base.as(DeclReferenceExprSyntax.self) { return reference.baseName.text }
        if let member = base.as(MemberAccessExprSyntax.self) { return member.declName.baseName.text }
        return nil
    }

    /// A class of this file without `Sendable`, or `any` of a package protocol that does not refine `Sendable`.
    private func isUnprotected(_ type: TypeSyntax) -> Swift::Bool {
        if let existential = type.as(SomeOrAnyTypeSyntax.self), existential.someOrAnySpecifier.text == "any" {
            guard let name = concurrencyLeafName(existential.constraint) else { return false }
            return concurrencyDeclaresProtocol(name, index: index) && !concurrencyRefinesSendable(name, index: index)
        }
        guard let identifier = type.as(IdentifierTypeSyntax.self), identifier.genericArgumentClause == nil,
            let declaredSendable = classes[identifier.name.text]
        else { return false }
        return !declaredSendable && !concurrencyRefinesSendable(identifier.name.text, index: index)
    }

    /// The returns of the closure whose value is its parameter, or an alias of it taken since it was last assigned.
    private static func escapes(in closure: ClosureExprSyntax) -> [AbsolutePosition] {
        let parameter: Swift::String
        if let signature = closure.signature?.parameterClause {
            switch signature {
            case .simpleInput(let list):
                guard let first = list.first else { return [] }
                parameter = first.name.text

            case .parameterClause(let clause):
                guard let first = clause.parameters.first else { return [] }
                parameter = (first.secondName ?? first.firstName).text
            }
        } else {
            parameter = "$0"
        }
        var aliases: Swift::Set<Swift::String> = [parameter]
        var found: [AbsolutePosition] = []
        let statements = closure.statements
        for statement in statements {
            let item = statement.item
            if statements.count == 1, let expression = item.as(ExprSyntax.self) {
                if Self.refers(expression, to: aliases) { found.append(expression.positionAfterSkippingLeadingTrivia) }
                continue
            }
            if let declaration = item.as(VariableDeclSyntax.self) {
                for binding in declaration.bindings {
                    guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { continue }
                    if let value = binding.initializer?.value, Self.refers(value, to: aliases) {
                        aliases.insert(name)
                    } else {
                        aliases.remove(name)
                    }
                }
                continue
            }
            if let assignment = Self.assignedName(item) {
                if assignment == parameter {
                    aliases = [parameter]
                } else {
                    aliases.remove(assignment)
                }
                continue
            }
            let returns = ConcurrencyReturnCollector(viewMode: .sourceAccurate)
            returns.walk(item)
            for returned in returns.expressions where Self.refers(returned, to: aliases) {
                found.append(returned.positionAfterSkippingLeadingTrivia)
            }
        }
        return found
    }

    private static func refers(_ expression: ExprSyntax, to names: Swift::Set<Swift::String>) -> Swift::Bool {
        var expression = expression
        while let parenthesized = expression.as(TupleExprSyntax.self), parenthesized.elements.count == 1,
            let only = parenthesized.elements.first, only.label == nil
        {
            expression = only.expression
        }
        guard let reference = expression.as(DeclReferenceExprSyntax.self) else { return false }
        return names.contains(reference.baseName.text)
    }

    private static func assignedName(_ item: CodeBlockItemSyntax.Item) -> Swift::String? {
        if let infix = item.as(InfixOperatorExprSyntax.self), infix.operator.is(AssignmentExprSyntax.self) {
            return infix.leftOperand.as(DeclReferenceExprSyntax.self)?.baseName.text
        }
        guard let assignment = concurrencyAssignment(item.as(SequenceExprSyntax.self)) else { return nil }
        return assignment.target.as(DeclReferenceExprSyntax.self)?.baseName.text
    }
}

/// The expressions a statement returns, not counting those of closures and functions nested in it.
internal final class ConcurrencyReturnCollector: SyntaxVisitor {
    var expressions: [ExprSyntax] = []

    override func visit(_ node: ReturnStmtSyntax) -> SyntaxVisitorContinueKind {
        if let expression = node.expression { expressions.append(expression) }
        return .skipChildren
    }

    override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
}
