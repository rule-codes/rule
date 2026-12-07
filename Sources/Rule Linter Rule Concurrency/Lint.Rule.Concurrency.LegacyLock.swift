public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// Shared state is owned by its lock, not guarded by a bare one (rule-codes/issues#11). A bare lock protects code,
    /// not data, so the compiler checks nothing; `Lock<Value>` and the standard library's `Mutex` own the value.
    public static let `legacy lock` = Lint.Rule(
        id: "legacy lock",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "legacy lock NSLock",
                source: "final class Cache { let lock = NSLock() }",
                path: "Sources/Concurrency Consumer/Cache.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "legacy lock unfair lock",
                source: "func f() { var l = os_unfair_lock() }",
                path: "Sources/Concurrency Consumer/Unfair.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "legacy lock void mutex beside a var",
                source: "final class Counter { let m = Mutex<Void>(())\nvar count = 0 }",
                path: "Sources/Concurrency Consumer/Counter.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "legacy lock owning lock",
                source: "final class Counter { let state = Lock(State())\nlet m = Mutex(0) }\nactor A { var n = 0 }",
                path: "Sources/Concurrency Consumer/Counter.swift",
                expectation: .clean
            ),
            .init(
                id: "legacy lock in tests",
                source: "final class Probe { let lock = NSLock() }",
                path: "Tests/Concurrency Consumer Tests/Probe.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard concurrencyIsSourceFile(source.file.name.path) else { return [] }
            let visitor = ConcurrencyLegacyLockVisitor(viewMode: .sourceAccurate)
            visitor.walk(source.tree)
            return visitor.findings.map { finding in
                concurrencyRecord(
                    finding.position,
                    in: source,
                    severity: severity,
                    identifier: "legacy lock",
                    message: finding.voidLock ? concurrencyLegacyVoidLockMessage : concurrencyLegacyLockMessage
                )
            }
        }
    )
}

internal let concurrencyLegacyLockMessage: Swift::String =
    "[legacy lock]: a bare lock guards code, not data, so the compiler checks nothing and the type needs "
    + "`@unchecked Sendable`. Put the state inside `Lock<Value>` (or the standard library's `Mutex`) so the lock owns "
    + "it and checks what crosses it, or make the type an actor."

internal let concurrencyLegacyVoidLockMessage: Swift::String =
    "[legacy lock]: a `Mutex<Void>` or `Lock<Void>` beside a stored `var` is a bare lock: it guards code, not data. "
    + "Move the `var` into the lock's value (`Lock<State>`, `Mutex<State>`), or make the type an actor."

internal final class ConcurrencyLegacyLockVisitor: SyntaxVisitor {
    struct Finding {
        let position: AbsolutePosition
        let voidLock: Swift::Bool
    }

    var findings: [Finding] = []

    private static let legacyTypes: Swift::Set<Swift::String> = [
        "NSLock", "NSRecursiveLock", "NSCondition", "os_unfair_lock", "pthread_mutex_t", "pthread_rwlock_t",
    ]

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        if Self.isLegacy(node) { findings.append(Finding(position: node.positionAfterSkippingLeadingTrivia, voidLock: false)) }
        return .visitChildren
    }

    override func visit(_ node: PatternBindingSyntax) -> SyntaxVisitorContinueKind {
        guard let type = node.typeAnnotation?.type,
            type.tokens(viewMode: .sourceAccurate).contains(where: { Self.legacyTypes.contains($0.text) })
        else { return .visitChildren }
        if let call = node.initializer?.value.as(FunctionCallExprSyntax.self), Self.isLegacy(call) {
            return .visitChildren
        }
        findings.append(Finding(position: node.positionAfterSkippingLeadingTrivia, voidLock: false))
        return .visitChildren
    }

    override func visit(_ node: MemberBlockSyntax) -> SyntaxVisitorContinueKind {
        let bindings = node.members.compactMap { $0.decl.as(VariableDeclSyntax.self) }
            .filter { declaration in
                !declaration.modifiers.contains { $0.name.tokenKind == .keyword(.static) || $0.name.tokenKind == .keyword(.class) }
            }
            .flatMap { declaration in declaration.bindings.map { (declaration, $0) } }
        let stored = bindings.filter { _, binding in Self.isStored(binding) }
        let voidLocks = stored.filter { _, binding in Self.isVoidLock(binding) }
        let hasVar = stored.contains { declaration, binding in
            declaration.bindingSpecifier.tokenKind == .keyword(.var) && !Self.isVoidLock(binding)
        }
        if hasVar {
            for (_, binding) in voidLocks {
                findings.append(Finding(position: binding.positionAfterSkippingLeadingTrivia, voidLock: true))
            }
        }
        let synced = ConcurrencySyncCallCollector(viewMode: .sourceAccurate)
        synced.walk(node)
        for (_, binding) in stored {
            guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                synced.bases.contains(name),
                let call = binding.initializer?.value.as(FunctionCallExprSyntax.self),
                Self.calleeName(call) == "DispatchQueue",
                !call.arguments.contains(where: { $0.expression.trimmedDescription.contains("concurrent") })
            else { continue }
            findings.append(Finding(position: binding.positionAfterSkippingLeadingTrivia, voidLock: false))
        }
        return .visitChildren
    }

    private static func isStored(_ binding: PatternBindingSyntax) -> Swift::Bool {
        guard let accessors = binding.accessorBlock?.accessors else { return true }
        guard case .accessors(let list) = accessors else { return false }
        return list.allSatisfy { accessor in
            ["willSet", "didSet"].contains(accessor.accessorSpecifier.text)
        }
    }

    private static func isVoidLock(_ binding: PatternBindingSyntax) -> Swift::Bool {
        if let type = binding.typeAnnotation?.type, let leaf = concurrencyLeafName(type), ["Mutex", "Lock"].contains(leaf) {
            return concurrencyGenericArguments(type).first.map(Self.isVoid) ?? false
        }
        guard let call = binding.initializer?.value.as(FunctionCallExprSyntax.self),
            let name = calleeName(call), ["Mutex", "Lock"].contains(name)
        else { return false }
        if let generic = call.calledExpression.as(GenericSpecializationExprSyntax.self),
            let first = generic.genericArgumentClause.arguments.first,
            case .type(let type) = first.argument
        {
            return isVoid(type)
        }
        guard call.arguments.count == 1, let only = call.arguments.first?.expression.as(TupleExprSyntax.self) else {
            return false
        }
        return only.elements.isEmpty
    }

    private static func isVoid(_ type: TypeSyntax) -> Swift::Bool {
        if let tuple = type.as(TupleTypeSyntax.self) { return tuple.elements.isEmpty }
        return concurrencyLeafName(type) == "Void"
    }

    static func calleeName(_ call: FunctionCallExprSyntax) -> Swift::String? {
        var callee = call.calledExpression
        if let generic = callee.as(GenericSpecializationExprSyntax.self) { callee = generic.expression }
        if let reference = callee.as(DeclReferenceExprSyntax.self) { return reference.baseName.text }
        if let member = callee.as(MemberAccessExprSyntax.self), member.declName.baseName.text != "init" {
            return member.declName.baseName.text
        }
        if let member = callee.as(MemberAccessExprSyntax.self), let base = member.base?.as(DeclReferenceExprSyntax.self) {
            return base.baseName.text
        }
        return nil
    }

    private static func isLegacy(_ call: FunctionCallExprSyntax) -> Swift::Bool {
        guard let name = calleeName(call) else { return false }
        if legacyTypes.contains(name) || name == "objc_sync_enter" { return true }
        let first = call.arguments.first
        switch name {
        case "OSAllocatedUnfairLock":
            return first?.label?.text == "uncheckedState"

        case "DispatchSemaphore":
            return first?.label?.text == "value"
                && first?.expression.as(IntegerLiteralExprSyntax.self)?.literal.text == "1"

        default:
            return false
        }
    }
}

/// The names that `.sync` is called on in a type: `queue` for `queue.sync { }` and `self.queue.sync { }`.
internal final class ConcurrencySyncCallCollector: SyntaxVisitor {
    var bases: Swift::Set<Swift::String> = []

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        guard node.declName.baseName.text == "sync", let base = node.base else { return .visitChildren }
        if let reference = base.as(DeclReferenceExprSyntax.self) {
            bases.insert(reference.baseName.text)
        } else if let member = base.as(MemberAccessExprSyntax.self), member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == "self" {
            bases.insert(member.declName.baseName.text)
        }
        return .visitChildren
    }
}
