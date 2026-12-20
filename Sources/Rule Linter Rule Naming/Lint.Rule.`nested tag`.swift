public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `nested tag` = Lint.Rule(
        id: "nested tag",
        default: .warning,
        controls: [
            .init(
                id: "nested tag empty nested",
                source: "enum Order { enum Tag {} }",
                path: "Sources/Naming Core/EmptyNestedTag.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "nested tag top level",
                source: "enum Tag {}",
                path: "Sources/Naming Core/TopLevelTag.swift",
                expectation: .clean
            ),
            .init(
                id: "nested tag witness key in same file",
                source: "extension Test.Trait { public struct Tag: Sendable {} }\nextension Test.Trait.Tag: Witness.Key { public static var liveValue: Int { 0 } }",
                path: "Sources/Naming Core/WitnessTag.swift",
                expectation: .clean
            ),
            .init(
                id: "nested tag with members only",
                source: "enum Order { enum Tag { static let name = \"order\" } }",
                path: "Sources/Naming Core/MemberTag.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "nested tag marker conformances only",
                source: "enum Order { enum Tag: Sendable, Hashable {} }\nextension Order.Tag: Equatable {}",
                path: "Sources/Naming Core/MarkerTag.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "nested tag behaviour on another type",
                source: "enum Order { enum Tag {} }\nextension Order: Witness.Key { static var liveValue: Int { 0 } }",
                path: "Sources/Naming Core/OtherBehaviour.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "nested tag data bearing",
                source: "enum Order { struct Tag { let value: Int } }",
                path: "Sources/Naming Core/DataBearingTag.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let extensions = NamingNestedTagConformanceCollector(viewMode: .sourceAccurate)
            extensions.walk(source.tree)
            let typesWithConformance = extensions.typesWithConformance
            return Lint.Syntax.collect(
                DeclSyntax.self,
                in: source.tree,
                where: { nestedTagIsEmptyTag($0, typesWithConformance: typesWithConformance) }
            )
            .compactMap { node in
                guard let name = node.as(StructDeclSyntax.self)?.name ?? node.as(EnumDeclSyntax.self)?.name else {
                    return nil
                }
                return Lint.Scope.record(
                    at: name,
                    in: source,
                    severity: severity,
                    identifier: "nested tag",
                    message: namingNestedTagMessage
                )
            }
        }
    )
}

private let namingNestedTagMessage: Swift::String =
    "[nested tag] [API-NAME-010a]: empty `Tag` sub-type nested inside another type "
    + "— the surrounding namespace MUST play the phantom role directly. "
    + "Use `Property<Order, T>` / `Tagged<Order, T>` instead of "
    + "`Property<Order.Tag, T>` / `Tagged<Order.Tag, T>`."

private func nestedTagIsEmptyTag(_ node: DeclSyntax, typesWithConformance: Swift::Set<Swift::String>) -> Swift::Bool {
    func conformsBeyondMarkers(_ group: some DeclGroupSyntax, name: Swift::String) -> Swift::Bool {
        nestedTagConformsBeyondMarkers(inheritance: group.inheritanceClause)
            || nestedTagQualifiedName(of: Syntax(group), name: name).map(typesWithConformance.contains) ?? false
    }
    if let structDecl = node.as(StructDeclSyntax.self) {
        return structDecl.name.text == "Tag"
            && !namingHasStoredInstanceProperty(structDecl.memberBlock)
            && nestedTagIsNested(Syntax(structDecl))
            && !conformsBeyondMarkers(structDecl, name: structDecl.name.text)
    }
    if let enumDecl = node.as(EnumDeclSyntax.self) {
        return enumDecl.name.text == "Tag"
            && !namingHasEnumCase(enumDecl.memberBlock)
            && nestedTagIsNested(Syntax(enumDecl))
            && !conformsBeyondMarkers(enumDecl, name: enumDecl.name.text)
    }
    return false
}

private func nestedTagIsNested(_ node: Syntax) -> Swift::Bool {
    var current: Syntax? = node.parent
    while let candidate = current {
        if candidate.is(StructDeclSyntax.self) { return true }
        if candidate.is(ClassDeclSyntax.self) { return true }
        if candidate.is(EnumDeclSyntax.self) { return true }
        if candidate.is(ActorDeclSyntax.self) { return true }
        if candidate.is(ExtensionDeclSyntax.self) { return true }
        current = candidate.parent
    }
    return false
}

private let nestedTagMarkerProtocols: Swift::Set<Swift::String> = [
    "Sendable", "Hashable", "Equatable", "Copyable", "Escapable", "BitwiseCopyable",
]

internal func nestedTagConformsBeyondMarkers(inheritance: InheritanceClauseSyntax?) -> Swift::Bool {
    inheritance?.inheritedTypes.contains { inherited in
        inherited.type.is(SuppressedTypeSyntax.self) == false
            && !nestedTagMarkerProtocols.contains(
                inherited.type.trimmedDescription.split(separator: ".").last.map(Swift::String.init) ?? ""
            )
    } ?? false
}

private func nestedTagQualifiedName(of node: Syntax, name: Swift::String) -> Swift::String? {
    var components: [Swift::String] = [name]
    var current: Syntax? = node.parent
    while let candidate = current {
        if let decl = candidate.as(StructDeclSyntax.self) {
            components.insert(decl.name.text, at: 0)
        } else if let decl = candidate.as(EnumDeclSyntax.self) {
            components.insert(decl.name.text, at: 0)
        } else if let decl = candidate.as(ClassDeclSyntax.self) {
            components.insert(decl.name.text, at: 0)
        } else if let decl = candidate.as(ActorDeclSyntax.self) {
            components.insert(decl.name.text, at: 0)
        } else if let decl = candidate.as(ExtensionDeclSyntax.self) {
            components.insert(decl.extendedType.trimmedDescription, at: 0)
            return components.joined(separator: ".")
        }
        current = candidate.parent
    }
    return components.joined(separator: ".")
}
