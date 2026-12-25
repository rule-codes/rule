#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `legacy lock` = Lint.Rule(.`legacy lock`, suppression: .next) { source in
            guard concurrencyIsSourceFile(source.address) else { return [] }
            return ConcurrencyLegacyLock.findings(in: source.tree).map { finding in
                if finding.voidLock { return Lint.Rule.Site(at: finding.position, case: "void lock") }
                if finding.recursive { return Lint.Rule.Site(at: finding.position, case: "recursive lock") }
                return Lint.Rule.Site(at: finding.position)
            }
        }
    }

    internal enum ConcurrencyLegacyLock {
        struct Finding {
            let position: AbsolutePosition
            var voidLock: Swift::Bool = false
            var recursive: Swift::Bool = false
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
            return [Finding(position: node.positionAfterSkippingLeadingTrivia, recursive: calleeName(node) == "NSRecursiveLock")]
        }

        private static func findings(_ node: PatternBindingSyntax) -> [Finding] {
            guard let type = node.typeAnnotation?.type,
                type.tokens(viewMode: .sourceAccurate).contains(where: { Self.legacyTypes.contains($0.text) })
            else { return [] }
            if let call = node.initializer?.value.as(FunctionCallExprSyntax.self), Self.isLegacy(call) {
                return []
            }
            let recursive = type.tokens(viewMode: .sourceAccurate).contains { $0.text == "NSRecursiveLock" }
            return [Finding(position: node.positionAfterSkippingLeadingTrivia, recursive: recursive)]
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
                findings.append(Finding(position: binding.positionAfterSkippingLeadingTrivia))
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
#endif
