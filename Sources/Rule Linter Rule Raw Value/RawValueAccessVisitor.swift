#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `raw value access` = Lint.Rule(.`raw value access`, default: .error, suppression: .next) { source in
            if source.file.name.id.split(separator: "/", omittingEmptySubsequences: true).dropLast().contains("Tests") {
                return []
            }
            if Lint.Brand.owned(Lint.Brand.vocabulary, in: source) { return [] }
            return RawValueAccessVisitor(
                importsCModule: rawValueImportsCModule(Syntax(source.tree)),
                index: source.index,
                aliases: rawValueTypeAliases(Syntax(source.tree))
            )
            .matches(in: source.tree)
        }
    }

    internal let rawValueCSystemModules: Swift::Set<Swift::String> = [
        "Glibc", "Musl", "Darwin", "WinSDK", "ucrt", "Android", "Bionic", "WASILibc",
    ]

    internal func rawValueImportsCModule(_ tree: Syntax) -> Swift::Bool {
        tree.tokens(viewMode: .sourceAccurate).contains { token in
            guard case .identifier(let name) = token.tokenKind,
                rawValueCSystemModules.contains(name),
                let path = token.parent?.as(ImportPathComponentSyntax.self)
            else { return false }
            return path.parent?.parent?.is(ImportDeclSyntax.self) ?? false
        }
    }

    internal func rawValueIsCConstantName(_ name: Swift::String) -> Swift::Bool {
        name.contains("_")
            && name.first.map { $0.isUppercase || $0 == "_" } == true
            && name.allSatisfy { $0 == "_" || $0.isNumber || ($0.isLetter && $0.isUppercase) }
    }

    internal let rawValueAccessFlaggedAccessors: Swift::Set<Swift::String> = ["rawValue"]

    internal func rawValueEnclosingParameter(
        named name: Swift::String,
        at node: Syntax
    ) -> FunctionParameterSyntax? {
        var current: Syntax? = node.parent
        while let candidate = current {
            if candidate.is(ClosureExprSyntax.self) { return nil }
            if let parameters = Lint.Scope.Declaration.parameters(of: candidate) {
                for parameter in parameters
                where (parameter.secondName ?? parameter.firstName).text == name {
                    return parameter
                }
                return nil
            }
            current = candidate.parent
        }
        return nil
    }

    internal func rawValueNormalizedTypeName(_ type: TypeSyntax) -> Swift::String {
        var current = type
        while true {
            if let attributed = current.as(AttributedTypeSyntax.self) {
                current = attributed.baseType
                continue
            }
            if let optional = current.as(OptionalTypeSyntax.self) {
                current = optional.wrappedType
                continue
            }
            if let implicit = current.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
                current = implicit.wrappedType
                continue
            }
            break
        }
        if let member = current.as(MemberTypeSyntax.self) { return member.name.text }
        if let identifier = current.as(IdentifierTypeSyntax.self) { return identifier.name.text }
        return current.trimmedDescription
    }

    internal func rawValueEnclosingTypeNames(at node: Syntax) -> Swift::Set<Swift::String> {
        var names: Swift::Set<Swift::String> = []
        var current: Syntax? = node.parent
        while let candidate = current {
            if let type = Lint.Scope.Declaration.nominal(candidate) { names.insert(type.name.text) }
            if let extensionDecl = candidate.as(ExtensionDeclSyntax.self) {
                names.insert(rawValueNormalizedTypeName(extensionDecl.extendedType))
            }
            current = candidate.parent
        }
        return names
    }

    internal let rawValueEnumRawTypes: Swift::Set<Swift::String> = [
        "String", "Character", "Int", "Int8", "Int16", "Int32", "Int64", "UInt", "UInt8", "UInt16", "UInt32",
        "UInt64", "Double", "Float",
    ]

    internal func rawValueReceiverIsRawValuedEnum(
        _ receiver: ExprSyntax,
        at node: Syntax,
        index: Lint.Source.Index
    ) -> Swift::Bool {
        func isRawValued(_ type: Swift::String) -> Swift::Bool {
            index.protocols(of: type).contains { conformance in
                let name = conformance.hasPrefix("Swift.") ? Swift::String(conformance.dropFirst(6)) : conformance
                return rawValueEnumRawTypes.contains(name)
            }
        }
        var current = receiver
        while true {
            if let optional = current.as(OptionalChainingExprSyntax.self) {
                current = optional.expression
                continue
            }
            if let forced = current.as(ForceUnwrapExprSyntax.self) {
                current = forced.expression
                continue
            }
            break
        }
        let name: Swift::String
        if let reference = current.as(DeclReferenceExprSyntax.self) {
            name = reference.baseName.text
            if let parameter = rawValueEnclosingParameter(named: name, at: node) {
                return isRawValued(rawValueNormalizedTypeName(parameter.type))
            }
        } else if let member = current.as(MemberAccessExprSyntax.self), member.base != nil {
            name = member.declName.baseName.text
        } else {
            return false
        }
        guard let first = name.first, first.isLowercase else { return false }
        return isRawValued(first.uppercased() + name.dropFirst())
    }

    internal struct RawValueAccessVisitor {
        let importsCModule: Swift::Bool
        let index: Lint.Source.Index
        let aliases: [Swift::String: Swift::String]
    }

    internal func rawValueTypeAliases(_ tree: Syntax) -> [Swift::String: Swift::String] {
        var aliases: [Swift::String: Swift::String] = [:]
        for node in tree.tokens(viewMode: .sourceAccurate) {
            guard node.tokenKind == .keyword(.typealias),
                let declaration = node.parent?.as(TypeAliasDeclSyntax.self)
            else { continue }
            aliases[declaration.name.text] = rawValueNormalizedTypeName(declaration.initializer.value)
        }
        return aliases
    }

    internal func rawValueStrippingUnwrap(_ expression: ExprSyntax) -> ExprSyntax {
        var current = expression
        while true {
            if let optional = current.as(OptionalChainingExprSyntax.self) {
                current = optional.expression
                continue
            }
            if let forced = current.as(ForceUnwrapExprSyntax.self) {
                current = forced.expression
                continue
            }
            return current
        }
    }

    internal func rawValueLocalBinding(
        named name: Swift::String,
        at node: Syntax
    ) -> (type: TypeSyntax?, initializer: ExprSyntax?)? {
        func bound(_ conditions: ConditionElementListSyntax) -> (type: TypeSyntax?, initializer: ExprSyntax?)? {
            for condition in conditions.reversed() {
                guard let binding = condition.condition.as(OptionalBindingConditionSyntax.self),
                    binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == name
                else { continue }
                return (binding.typeAnnotation?.type, binding.initializer?.value)
            }
            return nil
        }
        var child: Syntax = node
        var current: Syntax? = node.parent
        while let candidate = current {
            if Lint.Scope.Declaration.isCallable(candidate) || rawValueIsShorthandGetterAccessorBlock(candidate)
                || candidate.is(MemberBlockSyntax.self)
            {
                return nil
            }
            if let items = candidate.as(CodeBlockItemListSyntax.self) {
                for item in items.reversed() where item.position < child.position {
                    if let variable = item.item.as(VariableDeclSyntax.self) {
                        for binding in variable.bindings
                        where binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == name {
                            return (binding.typeAnnotation?.type, binding.initializer?.value)
                        }
                    }
                    if let guardStatement = item.item.as(GuardStmtSyntax.self), let found = bound(guardStatement.conditions) {
                        return found
                    }
                }
            }
            if let ifExpression = candidate.as(IfExprSyntax.self), child.id == Syntax(ifExpression.body).id,
                let found = bound(ifExpression.conditions)
            {
                return found
            }
            if let whileStatement = candidate.as(WhileStmtSyntax.self), child.id == Syntax(whileStatement.body).id,
                let found = bound(whileStatement.conditions)
            {
                return found
            }
            child = candidate
            current = candidate.parent
        }
        return nil
    }

    private func rawValueIsShorthandGetterAccessorBlock(_ node: Syntax) -> Swift::Bool {
        guard let block = node.as(AccessorBlockSyntax.self) else { return false }
        if case .getter = block.accessors { return true }
        return false
    }

    extension RawValueAccessVisitor {

        func matches(in tree: SourceFileSyntax) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(MemberAccessExprSyntax.self, in: tree, where: isFlagged)
                .map { Lint.Rule.Site($0.declName.baseName) }
        }

        private func isInsideBody(_ node: Syntax) -> Swift::Bool {
            var current: Syntax? = node.parent
            while let candidate = current {
                if candidate.is(FunctionDeclSyntax.self)
                    || candidate.is(InitializerDeclSyntax.self)
                    || candidate.is(DeinitializerDeclSyntax.self)
                    || candidate.is(ClosureExprSyntax.self)
                    || candidate.is(AccessorDeclSyntax.self)
                    || rawValueIsShorthandGetterAccessorBlock(candidate)
                {
                    return true
                }
                current = candidate.parent
            }
            return false
        }

        private func isFlagged(_ node: MemberAccessExprSyntax) -> Swift::Bool {
            guard isInsideBody(Syntax(node)) else { return false }
            let name = node.declName.baseName.text
            guard rawValueAccessFlaggedAccessors.contains(name) else {
                return false
            }
            if isDirectlyInsideInitializer(Syntax(node)) {
                return false
            }
            if let receiver = node.base, receiverLooksLikeEnumCaseAccess(receiver) {
                return false
            }
            if importsCModule, let receiver = node.base?.as(DeclReferenceExprSyntax.self),
                rawValueIsCConstantName(receiver.baseName.text)
            {
                return false
            }
            if let receiver = node.base, receiverIsEnclosingTypeInstance(receiver, at: Syntax(node)) {
                return false
            }
            if let receiver = node.base, rawValueReceiverIsRawValuedEnum(receiver, at: Syntax(node), index: index) {
                return false
            }
            if let receiver = node.base, receiverIsUnprovenLocal(receiver, at: Syntax(node)) {
                return false
            }
            return true
        }

        private func isDirectlyInsideInitializer(_ node: Syntax) -> Swift::Bool {
            var current: Syntax? = node.parent
            while let candidate = current {
                if candidate.is(InitializerDeclSyntax.self) { return true }
                if Lint.Scope.Declaration.isCallable(candidate) || rawValueIsShorthandGetterAccessorBlock(candidate)
                    || candidate.is(ClosureExprSyntax.self)
                {
                    return false
                }
                current = candidate.parent
            }
            return false
        }

        private func receiverIsEnclosingTypeInstance(
            _ receiver: ExprSyntax,
            at node: Syntax
        ) -> Swift::Bool {
            guard let reference = receiver.as(DeclReferenceExprSyntax.self) else { return false }
            let name = reference.baseName.text
            if name == "self" { return true }
            guard let parameter = rawValueEnclosingParameter(named: name, at: node) else {
                return false
            }
            return namesEnclosingType(parameter.type, at: node)
        }

        private func namesEnclosingType(_ type: TypeSyntax, at node: Syntax) -> Swift::Bool {
            let enclosing = rawValueEnclosingTypeNames(at: node)
            var written = rawValueNormalizedTypeName(type)
            var seen: Swift::Set<Swift::String> = []
            while true {
                if written == "Self" || enclosing.contains(written) { return true }
                guard seen.insert(written).inserted, let target = aliases[written] else { return false }
                written = target
            }
        }

        private func receiverIsUnprovenLocal(_ receiver: ExprSyntax, at node: Syntax) -> Swift::Bool {
            guard !rawValueEnclosingTypeNames(at: node).isEmpty,
                let reference = rawValueStrippingUnwrap(receiver).as(DeclReferenceExprSyntax.self),
                rawValueEnclosingParameter(named: reference.baseName.text, at: node) == nil,
                let binding = rawValueLocalBinding(named: reference.baseName.text, at: node)
            else { return false }
            return !isProvablyForeign(binding, at: node, depth: 0)
        }

        private func isProvablyForeign(
            _ binding: (type: TypeSyntax?, initializer: ExprSyntax?),
            at node: Syntax,
            depth: Swift::Int
        ) -> Swift::Bool {
            if let type = binding.type { return !namesEnclosingType(type, at: node) }
            guard let initializer = binding.initializer, depth < 8 else { return false }
            return isProvablyForeign(initializer, at: node, depth: depth + 1)
        }

        private func isProvablyForeign(_ expression: ExprSyntax, at node: Syntax, depth: Swift::Int) -> Swift::Bool {
            let expression = rawValueStrippingUnwrap(expression)
            if let reference = expression.as(DeclReferenceExprSyntax.self) {
                let name = reference.baseName.text
                if name == "self" { return false }
                if let parameter = rawValueEnclosingParameter(named: name, at: node) {
                    return !namesEnclosingType(parameter.type, at: node)
                }
                if let binding = rawValueLocalBinding(named: name, at: Syntax(reference)) {
                    return isProvablyForeign(binding, at: node, depth: depth)
                }
                return !(name.first?.isUppercase ?? false)
            }
            if let member = expression.as(MemberAccessExprSyntax.self) {
                guard let base = member.base else { return false }
                if let type = base.as(DeclReferenceExprSyntax.self)?.baseName.text,
                    type == "Self" || rawValueEnclosingTypeNames(at: node).contains(type)
                {
                    return false
                }
                return !isTypeChain(base)
            }
            return expression.is(SubscriptCallExprSyntax.self)
        }

        private func receiverLooksLikeEnumCaseAccess(_ base: ExprSyntax) -> Swift::Bool {
            guard let caseAccess = base.as(MemberAccessExprSyntax.self),
                let typeBase = caseAccess.base
            else { return false }
            return isTypeChain(typeBase)
        }

        private func isTypeChain(_ expr: ExprSyntax) -> Swift::Bool {
            if let ref = expr.as(DeclReferenceExprSyntax.self) {
                return ref.baseName.text.first?.isUppercase ?? false
            }
            if let member = expr.as(MemberAccessExprSyntax.self),
                let base = member.base
            {
                return isTypeChain(base)
                    && (member.declName.baseName.text.first?.isUppercase ?? false)
            }
            return false
        }
    }
#endif
