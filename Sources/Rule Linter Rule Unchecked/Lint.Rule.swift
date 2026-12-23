public import Lint
internal import Lint_Rule_Scope
internal import Rule_Definitions
internal import SwiftSyntax

extension Lint.Rule {
    public static let `unchecked call site` = Lint.Rule(.`unchecked call site`, default: .error, suppression: .next) { source in
        if Lint.Brand.owned(Lint.Brand.vocabulary, in: source) { return [] }
        return Lint.Syntax.collect(LabeledExprSyntax.self, in: source.tree).compactMap { node -> Lint.Rule.Site? in
            guard let label = node.label, label.text == "__unchecked",
                let call = node.parent?.parent?.as(FunctionCallExprSyntax.self),
                !uncheckedIsExtensionInitBottomOut(call: call, at: Syntax(node)),
                uncheckedIsConstruction(call.calledExpression),
                !uncheckedIsOwnConstant(call: call, at: Syntax(node)),
                !uncheckedIsOwnConstruction(call: call, at: Syntax(node))
            else { return nil }
            return Lint.Rule.Site(label)
        }
    }
}

internal func uncheckedIsExtensionInitBottomOut(
    call: FunctionCallExprSyntax,
    at node: Syntax
) -> Swift::Bool {
    var current: Syntax? = node.parent
    var initializer: InitializerDeclSyntax?
    while let candidate = current {
        if let found = candidate.as(InitializerDeclSyntax.self) {
            initializer = found
            break
        }
        if candidate.is(ClosureExprSyntax.self)
            || candidate.is(FunctionDeclSyntax.self)
            || candidate.is(AccessorDeclSyntax.self)
            || candidate.is(SubscriptDeclSyntax.self)
            || candidate.is(DeinitializerDeclSyntax.self)
        {
            return false
        }
        current = candidate.parent
    }
    guard let initializer else { return false }
    var owning: Syntax? = initializer.parent
    var extended: TypeSyntax?
    while let candidate = owning {
        if let extensionDecl = candidate.as(ExtensionDeclSyntax.self) {
            extended = extensionDecl.extendedType
            break
        }
        if candidate.is(StructDeclSyntax.self)
            || candidate.is(ClassDeclSyntax.self)
            || candidate.is(EnumDeclSyntax.self)
            || candidate.is(ActorDeclSyntax.self)
        {
            return false
        }
        owning = candidate.parent
    }
    guard let extended else { return false }
    let owner = uncheckedTypeNameTail(extended.trimmedDescription)
    return uncheckedCalleeNames(owner, in: call.calledExpression)
}

internal func uncheckedIsConstruction(_ callee: ExprSyntax) -> Swift::Bool {
    if let specialized = callee.as(GenericSpecializationExprSyntax.self) {
        return uncheckedIsConstruction(specialized.expression)
    }
    if let reference = callee.as(DeclReferenceExprSyntax.self) {
        return reference.baseName.text.first?.isUppercase ?? false
    }
    if let member = callee.as(MemberAccessExprSyntax.self) {
        let name = member.declName.baseName.text
        if name == "init" || (name.first?.isUppercase ?? false) { return true }
        guard let base = member.base else { return true }
        return uncheckedIsConstruction(base)
    }
    return true
}

internal func uncheckedIsOwnConstant(
    call: FunctionCallExprSyntax,
    at node: Syntax
) -> Swift::Bool {
    var current: Syntax? = node.parent
    var inBinding = false
    while let candidate = current {
        if candidate.is(PatternBindingSyntax.self) { inBinding = true }
        if candidate.is(ClosureExprSyntax.self)
            || candidate.is(FunctionDeclSyntax.self)
            || candidate.is(AccessorDeclSyntax.self)
            || candidate.is(InitializerDeclSyntax.self)
            || candidate.is(SubscriptDeclSyntax.self)
        {
            return false
        }
        var owner: Swift::String?
        if let extensionDecl = candidate.as(ExtensionDeclSyntax.self) {
            owner = uncheckedTypeNameTail(extensionDecl.extendedType.trimmedDescription)
        } else if let decl = candidate.asProtocol((any NamedDeclSyntax).self),
            candidate.is(StructDeclSyntax.self) || candidate.is(EnumDeclSyntax.self)
                || candidate.is(ClassDeclSyntax.self) || candidate.is(ActorDeclSyntax.self)
        {
            owner = decl.name.text
        }
        if let owner {
            return inBinding && uncheckedCalleeNames(owner, in: call.calledExpression)
        }
        current = candidate.parent
    }
    return false
}

internal func uncheckedTypeNameTail(_ written: Swift::String) -> Swift::String {
    let base = written.split(separator: "<", maxSplits: 1).first.map(Swift::String.init) ?? written
    return base.split(separator: ".").last.map(Swift::String.init) ?? base
}

internal func uncheckedCalleeNames(
    _ owner: Swift::String,
    in callee: ExprSyntax
) -> Swift::Bool {
    if let specialized = callee.as(GenericSpecializationExprSyntax.self) {
        return uncheckedCalleeNames(owner, in: specialized.expression)
    }
    if let reference = callee.as(DeclReferenceExprSyntax.self) {
        let name = reference.baseName.text
        return name == "Self" || name == owner
    }
    if let member = callee.as(MemberAccessExprSyntax.self) {
        if member.declName.baseName.text == owner { return true }
        guard member.declName.baseName.text == "init" else { return false }
        guard let base = member.base else { return true }
        return uncheckedCalleeNames(owner, in: base)
            || base.as(DeclReferenceExprSyntax.self)?.baseName.text == "self"
    }
    return false
}

internal func uncheckedIsOwnConstruction(
    call: FunctionCallExprSyntax,
    at node: Syntax
) -> Swift::Bool {
    var current: Syntax? = node.parent
    while let candidate = current {
        var owner: Swift::String?
        if let extensionDecl = candidate.as(ExtensionDeclSyntax.self) {
            owner = uncheckedTypeNameTail(extensionDecl.extendedType.trimmedDescription)
        } else if let decl = candidate.asProtocol((any NamedDeclSyntax).self),
            candidate.is(StructDeclSyntax.self) || candidate.is(EnumDeclSyntax.self)
                || candidate.is(ClassDeclSyntax.self) || candidate.is(ActorDeclSyntax.self)
        {
            owner = decl.name.text
        }
        if let owner {
            return uncheckedCalleeNames(Swift::String(owner.filter { $0 != "`" }), in: call.calledExpression)
        }
        current = candidate.parent
    }
    return false
}
