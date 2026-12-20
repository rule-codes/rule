public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `bounded index static capacity` = Lint.Rule(
        id: "bounded index static capacity",
        default: .warning,
        controls: [
            .init(
                id: "bounded index static capacity raw Int",
                source: "struct Buffer<let N: Int> { subscript(index: Int) -> Int { 0 } }",
                path: "Sources/Idiom Core/RawIndex.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "bounded index static capacity bounded",
                source: "struct Buffer<let N: Int> { subscript(index: Index<Int>.Bounded<N>) -> Int { 0 } }",
                path: "Sources/Idiom Core/BoundedIndex.swift",
                expectation: .clean
            ),
            .init(
                id: "bounded index static capacity raw Int in same-file extension",
                source: "struct Buffer<let N: Int> {}\nextension Buffer { subscript(index: Int) -> Int { 0 } }",
                path: "Sources/Idiom Core/ExtensionIndex.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "bounded index static capacity nested type extension",
                source: "extension Bitset { struct Static<let N: Int> {} }\nextension Bitset.Static { subscript(index: Int) -> Bool { false } }",
                path: "Sources/Idiom Core/NestedExtensionIndex.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "bounded index static capacity extension of a dynamic type",
                source: "struct Buffer<let N: Int> {}\nstruct Other {}\nextension Other { subscript(index: Int) -> Int { 0 } }",
                path: "Sources/Idiom Core/OtherIndex.swift",
                expectation: .clean
            ),
            .init(
                id: "bounded index static capacity dynamic",
                source: "struct Buffer { subscript(index: Int) -> Int { 0 } }",
                path: "Sources/Idiom Core/DynamicIndex.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            idiomBoundedIndexRecords(
                source,
                severity,
                valueGenericTypes: idiomValueGenericTypeNames(in: source.tree).union(source.index.valueGenerics)
            )
        }
    )
}

@usableFromInline
internal let idiomBoundedIndexMessage: Swift::String =
    "[bounded index static capacity] [IMPL-050]: subscript on a "
    + "static-capacity type (`<let N: Int>`) takes a raw `Int` index — "
    + "the capacity bound is dropped from the type system. Use "
    + "`Index<Element>.Bounded<N>` so the index cannot exceed `N` at "
    + "authoring time. Per [IMPL-052], unbounded variants MUST NOT "
    + "co-exist alongside bounded ones — bounded is the sole public API."

internal func idiomHasValueGenericParameter(_ clause: GenericParameterClauseSyntax?) -> Swift::Bool {
    guard let clause else { return false }
    for parameter in clause.parameters {
        if let specifier = parameter.specifier,
            case .keyword(.let) = specifier.tokenKind
        {
            return true
        }
    }
    return false
}

internal func idiomIsRawIntType(_ type: TypeSyntax) -> Swift::Bool {
    var current = type
    while let optional = current.as(OptionalTypeSyntax.self) {
        current = optional.wrappedType
    }
    while let iuo = current.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
        current = iuo.wrappedType
    }
    while let attributed = current.as(AttributedTypeSyntax.self) {
        current = attributed.baseType
    }
    if let identifier = current.as(IdentifierTypeSyntax.self),
        identifier.name.text == "Int"
    {
        return true
    }
    if let member = current.as(MemberTypeSyntax.self),
        member.name.text == "Int",
        let base = member.baseType.as(IdentifierTypeSyntax.self),
        base.name.text == "Swift"
    {
        return true
    }
    return false
}

internal func idiomTypeNames(of type: TypeSyntax) -> [Swift::String] {
    if let identifier = type.as(IdentifierTypeSyntax.self) {
        return [identifier.name.text]
    }
    if let member = type.as(MemberTypeSyntax.self) {
        return [member.name.text, member.trimmedDescription]
    }
    return []
}

internal func idiomValueGenericTypeNames(in tree: SourceFileSyntax) -> Swift::Set<Swift::String> {
    var names: Swift::Set<Swift::String> = []
    for (node, name) in Lint.Syntax.collect(DeclSyntax.self, in: tree).compactMap(idiomValueGenericDeclaration) {
        names.insert(name.text)
        var qualified = name.text
        var current = node.parent
        while let candidate = current {
            if let decl = candidate.as(StructDeclSyntax.self) {
                qualified = decl.name.text + "." + qualified
            } else if let decl = candidate.as(EnumDeclSyntax.self) {
                qualified = decl.name.text + "." + qualified
            } else if let decl = candidate.as(ExtensionDeclSyntax.self) {
                qualified = decl.extendedType.trimmedDescription + "." + qualified
                break
            }
            current = candidate.parent
        }
        names.insert(qualified)
    }
    return names
}

private func idiomValueGenericDeclaration(_ node: DeclSyntax) -> (Syntax, TokenSyntax)? {
    if let decl = node.as(StructDeclSyntax.self), idiomHasValueGenericParameter(decl.genericParameterClause) {
        return (Syntax(decl), decl.name)
    }
    if let decl = node.as(ClassDeclSyntax.self), idiomHasValueGenericParameter(decl.genericParameterClause) {
        return (Syntax(decl), decl.name)
    }
    if let decl = node.as(EnumDeclSyntax.self), idiomHasValueGenericParameter(decl.genericParameterClause) {
        return (Syntax(decl), decl.name)
    }
    return nil
}

internal func idiomBoundedIndexRecords(
    _ source: borrowing Lint.Source.Parsed,
    _ severity: Diagnostic.Severity,
    valueGenericTypes: Swift::Set<Swift::String>
) -> [Diagnostic.Record] {
    func valueGeneric(_ node: Syntax) -> Swift::Bool {
        if let decl = node.as(ExtensionDeclSyntax.self) {
            return idiomTypeNames(of: decl.extendedType).contains(where: valueGenericTypes.contains)
        }
        if let decl = node.as(StructDeclSyntax.self) { return idiomHasValueGenericParameter(decl.genericParameterClause) }
        if let decl = node.as(ClassDeclSyntax.self) { return idiomHasValueGenericParameter(decl.genericParameterClause) }
        if let decl = node.as(ActorDeclSyntax.self) { return idiomHasValueGenericParameter(decl.genericParameterClause) }
        if let decl = node.as(EnumDeclSyntax.self) { return idiomHasValueGenericParameter(decl.genericParameterClause) }
        return false
    }
    var matches: [Diagnostic.Record] = []
    for node in Lint.Syntax.collect(SubscriptDeclSyntax.self, in: source.tree) {
        guard sequence(first: Syntax(node), next: \.parent).contains(where: valueGeneric) else { continue }
        for parameter in node.parameterClause.parameters where idiomIsRawIntType(parameter.type) {
            matches.append(
                source.record(
                    at: parameter.firstName,
                    severity: severity,
                    identifier: "bounded index static capacity",
                    message: idiomBoundedIndexMessage
                )
            )
        }
    }
    return matches
}
