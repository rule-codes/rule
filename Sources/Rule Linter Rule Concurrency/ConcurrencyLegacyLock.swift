public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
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
            return ConcurrencyLegacyLock.findings(in: source.tree).map { finding in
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

internal enum ConcurrencyLegacyLock {
    struct Finding {
        let position: AbsolutePosition
        let voidLock: Swift::Bool
    }

    static func findings(in tree: SourceFileSyntax) -> [Finding] {
        var findings: [Finding] = []
        Lint.Syntax.walk(in: tree) { node in
            if let call = node.as(FunctionCallExprSyntax.self) {
                findings += Self.findings(call)
            } else if let binding = node.as(PatternBindingSyntax.self) {
                findings += Self.findings(binding)
            } else if let block = node.as(MemberBlockSyntax.self) {
                findings += Self.findings(block)
            }
            return .visitChildren
        }
        return findings
    }

    private static let legacyTypes: Swift::Set<Swift::String> = [
        "NSLock", "NSRecursiveLock", "NSCondition", "os_unfair_lock", "pthread_mutex_t", "pthread_rwlock_t",
    ]

    private static func findings(_ node: FunctionCallExprSyntax) -> [Finding] {
        guard Self.isLegacy(node) else { return [] }
        return [Finding(position: node.positionAfterSkippingLeadingTrivia, voidLock: false)]
    }

    private static func findings(_ node: PatternBindingSyntax) -> [Finding] {
        guard let type = node.typeAnnotation?.type,
            type.tokens(viewMode: .sourceAccurate).contains(where: { Self.legacyTypes.contains($0.text) })
        else { return [] }
        if let call = node.initializer?.value.as(FunctionCallExprSyntax.self), Self.isLegacy(call) {
            return []
        }
        return [Finding(position: node.positionAfterSkippingLeadingTrivia, voidLock: false)]
    }

    private static func findings(_ node: MemberBlockSyntax) -> [Finding] {
        var findings: [Finding] = []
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
        let synced = concurrencySyncBases(in: node)
        for (_, binding) in stored {
            guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                synced.contains(name),
                let call = binding.initializer?.value.as(FunctionCallExprSyntax.self),
                Self.calleeName(call) == "DispatchQueue",
                !call.arguments.contains(where: { $0.expression.trimmedDescription.contains("concurrent") })
            else { continue }
            findings.append(Finding(position: binding.positionAfterSkippingLeadingTrivia, voidLock: false))
        }
        return findings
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
