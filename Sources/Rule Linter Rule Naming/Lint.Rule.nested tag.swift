#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `nested tag` = Lint.Rule(.`nested tag`) { source in
            let typesWithConformance = NamingNestedTagConformanceCollector.typesWithConformance(in: source.tree)
            return Lint.Syntax.collect(
                DeclSyntax.self,
                in: source.tree,
                where: { nestedTagIsEmptyTag($0, typesWithConformance: typesWithConformance) }
            )
            .compactMap { node in
                guard let name = node.as(StructDeclSyntax.self)?.name ?? node.as(EnumDeclSyntax.self)?.name else {
                    return nil
                }
                return Lint.Rule.Site(name)
            }
        }
    }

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
            if Lint.Scope.Declaration.implementation(candidate) != nil { return true }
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
            if let decl = Lint.Scope.Declaration.implementation(candidate) {
                components.insert(Lint.Scope.Declaration.written(decl), at: 0)
                if decl.is(ExtensionDeclSyntax.self) { break }
            }
            current = candidate.parent
        }
        return components.joined(separator: ".")
    }
#endif
