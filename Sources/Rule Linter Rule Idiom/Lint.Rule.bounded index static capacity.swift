#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `bounded index static capacity` = Lint.Rule(.`bounded index static capacity`) { source in
            idiomBoundedIndexSites(
                in: source.tree,
                valueGenericTypes: idiomValueGenericTypeNames(in: source.tree).union(source.index.valueGenerics)
            )
        }
    }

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

    internal func idiomBoundedIndexSites(
        in tree: SourceFileSyntax,
        valueGenericTypes: Swift::Set<Swift::String>
    ) -> [Lint.Rule.Site] {
        func valueGeneric(_ node: Syntax) -> Swift::Bool {
            if let decl = node.as(ExtensionDeclSyntax.self) {
                return idiomTypeNames(of: decl.extendedType).contains(where: valueGenericTypes.contains)
            }
            return idiomHasValueGenericParameter(Lint.Scope.Declaration.nominal(node)?.genericParameterClause)
        }
        var matches: [Lint.Rule.Site] = []
        for node in Lint.Syntax.collect(SubscriptDeclSyntax.self, in: tree) {
            guard sequence(first: Syntax(node), next: \.parent).contains(where: valueGeneric) else { continue }
            for parameter in node.parameterClause.parameters where idiomIsRawIntType(parameter.type) {
                matches.append(Lint.Rule.Site(parameter.firstName))
            }
        }
        return matches
    }
#endif
