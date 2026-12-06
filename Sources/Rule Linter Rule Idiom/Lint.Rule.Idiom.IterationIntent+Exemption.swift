internal import SwiftSyntax

internal func idiomIterationIntentReferencesOwnershipAnnotatedBinding(
    _ loop: ForStmtSyntax
) -> Swift::Bool {
    let names = idiomEnclosingOwnershipAnnotatedParameterNames(Syntax(loop))
    guard !names.isEmpty else { return false }
    return idiomSubtreeReferencesAnyName(names, in: Syntax(loop.body))
}

private func idiomEnclosingOwnershipAnnotatedParameterNames(
    _ node: Syntax
) -> Swift::Set<Swift::String> {
    var current: Syntax? = node.parent
    while let candidate = current {
        if let function = candidate.as(FunctionDeclSyntax.self) {
            return idiomOwnershipAnnotatedParameterNames(
                function.signature.parameterClause.parameters
            )
        }
        if let initializer = candidate.as(InitializerDeclSyntax.self) {
            return idiomOwnershipAnnotatedParameterNames(
                initializer.signature.parameterClause.parameters
            )
        }
        if let subscriptDecl = candidate.as(SubscriptDeclSyntax.self) {
            return idiomOwnershipAnnotatedParameterNames(subscriptDecl.parameterClause.parameters)
        }
        current = candidate.parent
    }
    return []
}

private func idiomOwnershipAnnotatedParameterNames(
    _ parameters: FunctionParameterListSyntax
) -> Swift::Set<Swift::String> {
    var names: Swift::Set<Swift::String> = []
    for parameter in parameters {
        guard let attributed = parameter.type.as(AttributedTypeSyntax.self) else { continue }
        for specifier in attributed.specifiers {
            guard let simple = specifier.as(SimpleTypeSpecifierSyntax.self) else { continue }
            let kind = simple.specifier.tokenKind
            guard kind == .keyword(.borrowing) || kind == .keyword(.consuming) else { continue }
            names.insert((parameter.secondName ?? parameter.firstName).text)
            break
        }
    }
    return names
}

private func idiomSubtreeReferencesAnyName(
    _ names: Swift::Set<Swift::String>,
    in node: Syntax
) -> Swift::Bool {
    if node.is(ClosureExprSyntax.self) { return false }
    if node.is(FunctionDeclSyntax.self) { return false }
    if let reference = node.as(DeclReferenceExprSyntax.self) {
        return names.contains(reference.baseName.text)
    }
    for child in node.children(viewMode: .sourceAccurate) {
        if idiomSubtreeReferencesAnyName(names, in: child) { return true }
    }
    return false
}

/// The loop is result-builder content: the nearest enclosing declaration, past any closures, names a
/// result builder or has an opaque result (`var body: some View`), where a `for` statement builds content
/// and `forEach` would produce `()`.
internal func idiomLoopIsBuilderContent(_ loop: ForStmtSyntax) -> Swift::Bool {
    var node: Syntax? = Syntax(loop).parent
    while let current = node {
        if let attributes = idiomDeclarationAttributes(current) {
            return idiomAttributesNameABuilder(attributes)
                || idiomDeclarationResultIsOpaque(current)
        }
        node = current.parent
    }
    return false
}

private func idiomDeclarationAttributes(_ node: Syntax) -> AttributeListSyntax? {
    if let decl = node.as(FunctionDeclSyntax.self) { return decl.attributes }
    if let decl = node.as(InitializerDeclSyntax.self) { return decl.attributes }
    if let decl = node.as(SubscriptDeclSyntax.self) { return decl.attributes }
    if let decl = node.as(VariableDeclSyntax.self) { return decl.attributes }
    if let decl = node.as(AccessorDeclSyntax.self) { return decl.attributes }
    return nil
}

private func idiomAttributesNameABuilder(_ attributes: AttributeListSyntax) -> Swift::Bool {
    for element in attributes {
        guard case .attribute(let attribute) = element else { continue }
        let name = attribute.attributeName.trimmedDescription
        let simple = name.split(separator: ".").last.map(Swift::String.init) ?? name
        if simple.hasSuffix("Builder") { return true }
    }
    return false
}

private func idiomDeclarationResultIsOpaque(_ node: Syntax) -> Swift::Bool {
    if let decl = node.as(FunctionDeclSyntax.self) {
        return idiomTypeIsOpaque(decl.signature.returnClause?.type)
    }
    if let decl = node.as(SubscriptDeclSyntax.self) {
        return idiomTypeIsOpaque(decl.returnClause.type)
    }
    if let decl = node.as(VariableDeclSyntax.self) {
        for binding in decl.bindings where idiomTypeIsOpaque(binding.typeAnnotation?.type) {
            return true
        }
        return false
    }
    if let decl = node.as(AccessorDeclSyntax.self) {
        let property = decl.parent?.parent?.parent?.as(PatternBindingSyntax.self)
        return idiomTypeIsOpaque(property?.typeAnnotation?.type)
    }
    return false
}

private func idiomTypeIsOpaque(_ type: TypeSyntax?) -> Swift::Bool {
    guard let type = type?.as(SomeOrAnyTypeSyntax.self) else { return false }
    return type.someOrAnySpecifier.tokenKind == .keyword(.some)
}

