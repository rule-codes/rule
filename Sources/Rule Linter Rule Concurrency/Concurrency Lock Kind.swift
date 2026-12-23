#if Command
    internal import SwiftSyntax

    internal enum `Concurrency Lock Kind`: Swift::Equatable {
        case owning
        case async
        case foundation
        case recursive
        case dispatch
        case other
    }

    extension `Concurrency Lock Kind` {
        private static let foundationTypes: Swift::Set<Swift::String> = ["NSLock", "OSAllocatedUnfairLock"]

        private static let primitiveTypes: Swift::Set<Swift::String> = [
            "NSCondition", "NSConditionLock", "os_unfair_lock", "os_unfair_lock_s", "pthread_mutex_t", "pthread_rwlock_t",
            "pthread_cond_t", "SRWLOCK", "CRITICAL_SECTION", "CONDITION_VARIABLE", "Condvar",
        ]

        internal init?(path: [Swift::String]) {
            guard let leaf = path.last else { return nil }
            if leaf == "NSRecursiveLock" {
                self = .recursive
            } else if Self.foundationTypes.contains(leaf) {
                self = .foundation
            } else if Self.primitiveTypes.contains(leaf) || path.dropLast().contains("Synchronizer") {
                self = .other
            } else if leaf == "Mutex" {
                self =
                    if path.contains("Async") {
                        .async
                    } else if path.count == 1 || path == ["Synchronization", "Mutex"] {
                        .owning
                    } else {
                        .other
                    }
            } else if path == ["Lock"] {
                self = .owning
            } else if path.suffix(2) == ["Lock", "Spin"] || path.suffix(2) == ["Thread", "Condition"] {
                self = .other
            } else {
                return nil
            }
        }

        internal init?(type: TypeSyntax) {
            if let path = concurrencyTypePath(type), let kind = Self(path: path),
                path != ["Lock"] || type.as(IdentifierTypeSyntax.self)?.genericArgumentClause != nil
            {
                self = kind
                return
            }
            guard let kind = concurrencyTypeChildren(type).lazy.compactMap(Self.init(type:)).first else { return nil }
            self = kind
        }

        internal init?(call: FunctionCallExprSyntax) {
            guard let path = concurrencyCalleePath(call) else { return nil }
            if let kind = Self(path: path),
                path != ["Lock"] || (call.arguments.count == 1 && call.arguments.first?.label == nil)
            {
                self = kind
            } else if concurrencyIsOnePermit(call), let leaf = path.last, leaf.hasSuffix("Semaphore") {
                self = leaf == "DispatchSemaphore" ? .dispatch : .other
            } else {
                return nil
            }
        }

        internal init?(binding: PatternBindingSyntax) {
            if let type = binding.typeAnnotation?.type, let kind = Self(type: type) {
                self = kind
            } else if let call = binding.initializer?.value.as(FunctionCallExprSyntax.self), let kind = Self(call: call) {
                self = kind
            } else if let kind = Self(assigned: binding) {
                self = kind
            } else {
                return nil
            }
        }

        private init?(assigned binding: PatternBindingSyntax) {
            guard let type = binding.typeAnnotation?.type,
                let leaf = concurrencyTypePath(type)?.last, leaf.hasSuffix("Semaphore"),
                let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                let block = concurrencyEnclosingMemberBlock(Syntax(binding))
            else { return nil }
            guard concurrencyOnePermitNames(in: block).contains(name) else { return nil }
            self = leaf == "DispatchSemaphore" ? .dispatch : .other
        }
    }

    internal func concurrencyTypePath(_ type: TypeSyntax) -> [Swift::String]? {
        if let identifier = type.as(IdentifierTypeSyntax.self) { return [identifier.name.text] }
        if let member = type.as(MemberTypeSyntax.self) {
            return (concurrencyTypePath(member.baseType) ?? []) + [member.name.text]
        }
        return nil
    }

    internal func concurrencyTypeChildren(_ type: TypeSyntax) -> [TypeSyntax] {
        if let member = type.as(MemberTypeSyntax.self) {
            return concurrencyGenericArguments(type) + [member.baseType]
        }
        if type.is(IdentifierTypeSyntax.self) { return concurrencyGenericArguments(type) }
        if let optional = type.as(OptionalTypeSyntax.self) { return [optional.wrappedType] }
        if let optional = type.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) { return [optional.wrappedType] }
        if let attributed = type.as(AttributedTypeSyntax.self) { return [attributed.baseType] }
        if let array = type.as(ArrayTypeSyntax.self) { return [array.element] }
        if let dictionary = type.as(DictionaryTypeSyntax.self) { return [dictionary.value] }
        if let tuple = type.as(TupleTypeSyntax.self) { return tuple.elements.map(\.type) }
        return []
    }

    internal func concurrencyCalleePath(_ call: FunctionCallExprSyntax) -> [Swift::String]? {
        var callee = call.calledExpression
        if let generic = callee.as(GenericSpecializationExprSyntax.self) { callee = generic.expression }
        guard var path = concurrencyExpressionPath(callee) else { return nil }
        if path.last == "init" { path.removeLast() }
        return path
    }

    internal func concurrencyExpressionPath(_ expression: ExprSyntax) -> [Swift::String]? {
        if let reference = expression.as(DeclReferenceExprSyntax.self) { return [reference.baseName.text] }
        if let generic = expression.as(GenericSpecializationExprSyntax.self) { return concurrencyExpressionPath(generic.expression) }
        guard let member = expression.as(MemberAccessExprSyntax.self), let base = member.base,
            let path = concurrencyExpressionPath(base)
        else { return nil }
        return path + [member.declName.baseName.text]
    }

    internal func concurrencyIsOnePermit(_ call: FunctionCallExprSyntax) -> Swift::Bool {
        guard call.arguments.count == 1, let only = call.arguments.first?.expression.as(IntegerLiteralExprSyntax.self) else {
            return false
        }
        return only.literal.text == "1"
    }

    internal func concurrencyEnclosingMemberBlock(_ node: Syntax) -> MemberBlockSyntax? {
        var current = node.parent
        while let next = current {
            if let block = next.as(MemberBlockSyntax.self) { return block }
            current = next.parent
        }
        return nil
    }

    internal func concurrencyIsStored(_ binding: PatternBindingSyntax) -> Swift::Bool {
        guard let accessors = binding.accessorBlock?.accessors else { return true }
        guard case .accessors(let list) = accessors else { return false }
        return list.allSatisfy { accessor in
            ["willSet", "didSet"].contains(accessor.accessorSpecifier.text)
        }
    }

    internal func concurrencyIsKept(_ declaration: VariableDeclSyntax) -> Swift::Bool {
        guard let parent = declaration.parent else { return false }
        if parent.is(MemberBlockItemSyntax.self) { return true }
        var item = parent.as(CodeBlockItemSyntax.self)
        while let current = item {
            guard let above = current.parent?.parent else { return false }
            if above.is(SourceFileSyntax.self) { return true }
            guard above.is(IfConfigClauseSyntax.self) else { return false }
            item = above.parent?.parent?.parent?.as(CodeBlockItemSyntax.self)
        }
        return false
    }
#endif
