#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `existential parameter` = Lint.Rule(.`existential parameter`) { source in
            let path = source.file.name.id
            guard path.hasPrefix("Sources/") || path.contains("/Sources/") else {
                return []
            }
            return idiomExistentialParameterSites(source)
        }
    }

    internal func idiomExistentialParameterUnwrapped(_ type: TypeSyntax) -> TypeSyntax {
        if let attributed = type.as(AttributedTypeSyntax.self) {
            return idiomExistentialParameterUnwrapped(attributed.baseType)
        }
        if let optional = type.as(OptionalTypeSyntax.self) {
            return idiomExistentialParameterUnwrapped(optional.wrappedType)
        }
        if let tuple = type.as(TupleTypeSyntax.self), tuple.elements.count == 1, let only = tuple.elements.first {
            return idiomExistentialParameterUnwrapped(only.type)
        }
        return type
    }

    internal func idiomExistentialParameterIsIsolated(_ type: TypeSyntax) -> Bool {
        guard let attributed = type.as(AttributedTypeSyntax.self) else { return false }
        return attributed.specifiers.contains { specifier in
            specifier.as(SimpleTypeSpecifierSyntax.self)?.specifier.tokenKind == .keyword(.isolated)
        }
    }

    internal let idiomExistentialParameterObjectiveCPrefixes: [Swift::String] = [
        "MTL", "MTK", "CA", "CI", "NS", "UI", "CK", "AV", "WK",
    ]

    internal func idiomExistentialParameterIsObjectiveCProtocol(_ constraint: Swift::String) -> Bool {
        idiomExistentialParameterObjectiveCPrefixes.contains { prefix in
            guard constraint.hasPrefix(prefix) else { return false }
            let rest = constraint.dropFirst(prefix.count)
            return rest.first?.isUppercase == true && rest.dropFirst().first?.isLowercase == true
        }
    }

    internal let idiomExistentialParameterKeyPathKinds: Set<Swift::String> = [
        "AnyKeyPath", "PartialKeyPath", "KeyPath", "WritableKeyPath", "ReferenceWritableKeyPath",
    ]

    internal let idiomExistentialParameterSendable: Set<Swift::String> = [
        "Sendable", "Swift.Sendable", "Swift::Sendable",
    ]

    internal func idiomExistentialParameterIsSendableKeyPath(_ constraint: TypeSyntax) -> Bool {
        guard let composition = constraint.as(CompositionTypeSyntax.self), composition.elements.count == 2 else {
            return false
        }
        let types = composition.elements.map(\.type)
        return types.contains(where: idiomExistentialParameterKeyPathKind)
            && types.contains { idiomExistentialParameterSendable.contains($0.trimmedDescription) }
    }

    internal func idiomExistentialParameterKeyPathKind(_ type: TypeSyntax) -> Bool {
        if let identifier = type.as(IdentifierTypeSyntax.self) {
            return idiomExistentialParameterKeyPathKinds.contains(identifier.name.text)
        }
        if let member = type.as(MemberTypeSyntax.self) {
            return member.baseType.trimmedDescription == "Swift"
                && idiomExistentialParameterKeyPathKinds.contains(member.name.text)
        }
        return false
    }

    extension Idiom {
        internal enum Witness {}
    }

    extension Idiom.Witness {
        static func matches(_ parameter: FunctionParameterSyntax, index: Lint.Source.Index) -> Bool {
            guard let list = parameter.parent?.as(FunctionParameterListSyntax.self),
                let signature = list.parent?.parent?.as(FunctionSignatureSyntax.self),
                let type = parameter.type.as(SomeOrAnyTypeSyntax.self),
                type.someOrAnySpecifier.tokenKind == .keyword(.any)
            else {
                return false
            }
            let label = parameter.firstName.text
            let constraint = type.constraint.trimmedDescription
            if let function = signature.parent, function.as(FunctionDeclSyntax.self)?.name.text == "createBuildCommands" {
                return list.count == 2 && label == "target"
                    && ["Target", "PackagePlugin.Target", "PackagePlugin::Target"].contains(constraint)
                    && Self.conforms(function, to: ["BuildToolPlugin", "PackagePlugin.BuildToolPlugin", "PackagePlugin::BuildToolPlugin"], index: index)
            }
            guard list.count == 1 else { return false }
            if let function = signature.parent, function.as(FunctionDeclSyntax.self)?.name.text == "defaultVisit" {
                return label == "_" && ["Markup", "Markdown.Markup", "Markdown::Markup"].contains(constraint)
                    && Self.conforms(function, to: Self.markup, index: index)
            }
            return switch signature.parent {
            case let function? where function.as(FunctionDeclSyntax.self)?.name.text == "encode":
                label == "to" && ["Encoder", "Swift.Encoder", "Swift::Encoder"].contains(constraint)
                    && Self.conforms(function, to: Self.coding("Encodable"), index: index)

            case let initializer? where initializer.is(InitializerDeclSyntax.self):
                label == "from" && ["Decoder", "Swift.Decoder", "Swift::Decoder"].contains(constraint)
                    && Self.conforms(initializer, to: Self.coding("Decodable"), index: index)

            default:
                false
            }
        }

        static let markup: Set<Swift::String> = [
            "MarkupVisitor", "Markdown.MarkupVisitor", "Markdown::MarkupVisitor",
            "MarkupWalker", "Markdown.MarkupWalker", "Markdown::MarkupWalker",
            "MarkupRewriter", "Markdown.MarkupRewriter", "Markdown::MarkupRewriter",
        ]

        static func coding(_ requirement: Swift::String) -> Set<Swift::String> {
            [
                requirement, "Swift.\(requirement)", "Swift::\(requirement)",
                "Codable", "Swift.Codable", "Swift::Codable",
            ]
        }

        static func conforms(_ member: Syntax, to accepted: Set<Swift::String>, index: Lint.Source.Index) -> Bool {
            guard
                let group = sequence(first: member, next: \.parent)
                    .dropFirst()
                    .lazy
                    .compactMap({ $0.asProtocol((any DeclGroupSyntax).self) })
                    .first
            else {
                return false
            }
            if group.inheritanceClause?.inheritedTypes.contains(where: { accepted.contains($0.type.trimmedDescription) })
                ?? false
            {
                return true
            }
            let owner: Swift::String? =
                if let decl = group.as(ExtensionDeclSyntax.self) {
                    decl.extendedType.trimmedDescription
                } else if let decl = group.asProtocol((any NamedDeclSyntax).self) {
                    decl.name.text
                } else {
                    nil
                }
            guard let owner else { return false }
            return !index.protocols(reachableFrom: owner).isDisjoint(with: accepted)
        }
    }
#endif
