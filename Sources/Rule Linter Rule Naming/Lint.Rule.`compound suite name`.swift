public import Lint
internal import Lint_Rule_Scope
internal import Rule_Definitions
internal import SwiftSyntax

extension Lint.Rule {
    public static let `compound suite name` = Lint.Rule(
        .`compound suite name`,
        repair: { source in namingCompoundSuiteRepair(source) }
    ) { source in
        let file = source.path.underlying.split(separator: "/").last?.dropLast(".swift".count).filter { $0 != "`" }
        return Lint.Syntax.collect(DeclSyntax.self, in: source.tree).compactMap { declaration in
            guard let name = compoundSuiteUnlawfulName(declaration) else { return nil }
            let isMember = declaration.parent?.is(MemberBlockItemSyntax.self) == true
            if !isMember, file?.hasSuffix(" Tests") == true, Lint.Syntax.Identifier.unescaped(name.text) == file { return nil }
            return Lint.Rule.Site(name)
        }
    }
}

private func compoundSuiteHasSuiteAttribute(_ attributes: AttributeListSyntax) -> Swift::Bool {
    for attribute in attributes {
        guard let attr = attribute.as(AttributeSyntax.self) else { continue }
        if attr.attributeName.trimmedDescription == "Suite" { return true }
    }
    return false
}

private let compoundSuiteCategories: Swift::Set<Swift::String> = [
    "Unit", "Edge Case", "Integration", "Performance",
]

private func compoundSuiteIsConcatenated(_ name: TokenSyntax) -> Swift::Bool {
    let unescaped = Lint.Syntax.Identifier.unescaped(name.text)
    return unescaped.hasSuffix("Tests") && !unescaped.hasSuffix(" Tests")
}

private func compoundSuiteIsSingleWordFallback(_ name: TokenSyntax) -> Swift::Bool {
    let unescaped = Lint.Syntax.Identifier.unescaped(name.text)
    guard name.text.hasPrefix("`"), unescaped.hasSuffix(" Tests") else { return false }
    let word = unescaped.dropLast(" Tests".count)
    guard let first = word.first else { return false }
    return first.isUppercase && !word.contains(" ")
}

private func compoundSuiteIsTestNamespace(_ container: Syntax) -> Swift::Bool {
    if let extensionDecl = container.as(ExtensionDeclSyntax.self) {
        let last =
            extensionDecl.extendedType.as(MemberTypeSyntax.self)?.name
            ?? extensionDecl.extendedType.as(IdentifierTypeSyntax.self)?.name
        guard let last else { return false }
        let unescaped = Lint.Syntax.Identifier.unescaped(last.text)
        return unescaped == "Test" || unescaped.hasSuffix(" Tests")
    }
    let name = container.as(EnumDeclSyntax.self)?.name ?? container.as(StructDeclSyntax.self)?.name
    guard let name else { return false }
    return Lint.Syntax.Identifier.unescaped(name.text) == "Test"
}

private func compoundSuiteIsLawful(_ node: Syntax, name: TokenSyntax) -> Swift::Bool {
    guard node.parent?.is(MemberBlockItemSyntax.self) == true,
        let container = node.parent?.parent?.parent?.parent
    else {
        return compoundSuiteIsSingleWordFallback(name)
    }
    let isCategory = compoundSuiteCategories.contains(Lint.Syntax.Identifier.unescaped(name.text))
    if isCategory, compoundSuiteIsTestNamespace(container) { return true }
    if !container.is(ExtensionDeclSyntax.self),
        let group = container.asProtocol((any DeclGroupSyntax).self),
        compoundSuiteHasSuiteAttribute(group.attributes)
    {
        return isCategory
    }
    if let extensionDecl = container.as(ExtensionDeclSyntax.self) {
        if isCategory { return extensionDecl.extendedType.is(MemberTypeSyntax.self) }
        return !compoundSuiteIsConcatenated(name)
    }
    guard
        container.is(StructDeclSyntax.self)
            || container.is(EnumDeclSyntax.self)
            || container.is(ClassDeclSyntax.self)
            || container.is(ActorDeclSyntax.self)
    else { return false }
    return !isCategory && !compoundSuiteIsConcatenated(name)
}

private func compoundSuiteUnlawfulName(_ declaration: DeclSyntax) -> TokenSyntax? {
    let suite: (attributes: AttributeListSyntax, name: TokenSyntax)? =
        if let node = declaration.as(StructDeclSyntax.self) {
            (node.attributes, node.name)
        } else if let node = declaration.as(ClassDeclSyntax.self) {
            (node.attributes, node.name)
        } else if let node = declaration.as(ActorDeclSyntax.self) {
            (node.attributes, node.name)
        } else if let node = declaration.as(EnumDeclSyntax.self) {
            (node.attributes, node.name)
        } else {
            nil
        }
    guard let suite, compoundSuiteHasSuiteAttribute(suite.attributes),
        !compoundSuiteIsLawful(Syntax(declaration), name: suite.name)
    else { return nil }
    return suite.name
}
