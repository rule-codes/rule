#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `tagged extension public init` = Lint.Rule(.`tagged extension public init`) { source in
            if Lint.Brand.owned(Lint.Brand.vocabulary, in: source) { return [] }
            return `Raw Value Tagged Extension Public Init Visitor`.found(in: source.tree)
        }
    }

    private let taggedExtensionPublicInitProtocolWitnessCitations: [Swift::String: Swift::String] = [
        "ExpressibleByIntegerLiteral":
            "Swift.ExpressibleByIntegerLiteral — init(integerLiteral:) protocol witness",
        "ExpressibleByFloatLiteral":
            "Swift.ExpressibleByFloatLiteral — init(floatLiteral:) protocol witness",
        "ExpressibleByUnicodeScalarLiteral":
            "Swift.ExpressibleByUnicodeScalarLiteral — init(unicodeScalarLiteral:) protocol witness",
        "ExpressibleByExtendedGraphemeClusterLiteral":
            "Swift.ExpressibleByExtendedGraphemeClusterLiteral — init(extendedGraphemeClusterLiteral:) protocol witness",
        "ExpressibleByStringLiteral":
            "Swift.ExpressibleByStringLiteral — init(stringLiteral:) protocol witness",
        "ExpressibleByBooleanLiteral":
            "Swift.ExpressibleByBooleanLiteral — init(booleanLiteral:) protocol witness",
        "ExpressibleByStringInterpolation":
            "Swift.ExpressibleByStringInterpolation — init(stringInterpolation:) protocol witness",
        "ExpressibleByArrayLiteral":
            "Swift.ExpressibleByArrayLiteral — init(arrayLiteral:) protocol witness",
        "ExpressibleByDictionaryLiteral":
            "Swift.ExpressibleByDictionaryLiteral — init(dictionaryLiteral:) protocol witness",
        "ExpressibleByNilLiteral": "Swift.ExpressibleByNilLiteral — init(nilLiteral:) protocol witness",
        "LosslessStringConvertible": "Swift.LosslessStringConvertible — init?(_:) protocol witness",
        "RawRepresentable": "Swift.RawRepresentable — init?(rawValue:) protocol witness",
        "Decodable": "Swift.Decodable — init(from:) protocol witness",
        "Codable": "Swift.Codable — Decodable.init(from:) protocol witness",
        "Protocol":
            "Rule hoisted-protocol witness ([API-IMPL-009] pattern; e.g., Carrier.Protocol)",
        "`Protocol`":
            "Rule hoisted-protocol witness ([API-IMPL-009] pattern; e.g., Carrier.`Protocol`)",
    ]

    internal enum `Raw Value Tagged Extension Public Init Visitor` {
    }

    extension `Raw Value Tagged Extension Public Init Visitor` {
        private static func extendsTagged(_ extendedType: TypeSyntax) -> Bool {
            if let identifier = extendedType.as(IdentifierTypeSyntax.self) {
                return Lint.Syntax.Identifier.unescaped(identifier.name.text) == "Tagged"
            }
            if let member = extendedType.as(MemberTypeSyntax.self) {
                return Lint.Syntax.Identifier.unescaped(member.name.text) == "Tagged"
            }
            return false
        }

        private static func hasPublicModifier(_ modifiers: DeclModifierListSyntax) -> Bool {
            for modifier in modifiers {
                if modifier.name.tokenKind == .keyword(.public)
                    || modifier.name.tokenKind == .keyword(.open)
                {
                    return true
                }
            }
            return false
        }

        private static func hasExplicitNonPublicAccessModifier(_ modifiers: DeclModifierListSyntax) -> Bool {
            for modifier in modifiers {
                switch modifier.name.tokenKind {
                case .keyword(.private), .keyword(.fileprivate), .keyword(.internal):
                    return true

                default:
                    continue
                }
            }
            return false
        }

        private static func isEffectivelyPublicInit(
            initModifiers: DeclModifierListSyntax,
            extensionModifiers: DeclModifierListSyntax
        ) -> Bool {
            if hasPublicModifier(initModifiers) {
                return true
            }
            if hasExplicitNonPublicAccessModifier(initModifiers) {
                return false
            }
            return hasPublicModifier(extensionModifiers)
        }

        private static func inheritanceLeafNames(_ clause: InheritanceClauseSyntax?) -> [Swift::String] {
            guard let clause else { return [] }
            var names: [Swift::String] = []
            for inherited in clause.inheritedTypes {
                if let identifier = inherited.type.as(IdentifierTypeSyntax.self) {
                    names.append(identifier.name.text)
                } else if let member = inherited.type.as(MemberTypeSyntax.self) {
                    names.append(member.name.text)
                }
            }
            return names
        }

        private static func isFreeGenericTagDomainExtension(_ clause: GenericWhereClauseSyntax?) -> Swift::Bool {
            guard let clause else { return false }
            var bindsUnderlying = false
            var bindsTag = false
            for requirement in clause.requirements {
                guard let sameType = requirement.requirement.as(SameTypeRequirementSyntax.self) else {
                    continue
                }
                let lhs = sameType.leftType.trimmedDescription
                if lhs == "Underlying" {
                    bindsUnderlying = true
                } else if lhs == "Tag" {
                    bindsTag = true
                }
            }
            return bindsUnderlying && !bindsTag
        }

        static func found(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(ExtensionDeclSyntax.self, in: tree).flatMap { node -> [Lint.Rule.Site] in
                guard extendsTagged(node.extendedType) else { return [] }
                let conformingProtocols = inheritanceLeafNames(node.inheritanceClause)
                let isProtocolWitnessExtension = conformingProtocols.contains { proto in
                    taggedExtensionPublicInitProtocolWitnessCitations[proto] != nil
                }
                if isProtocolWitnessExtension || isFreeGenericTagDomainExtension(node.genericWhereClause) {
                    return []
                }
                return node.memberBlock.members.compactMap { member -> Lint.Rule.Site? in
                    guard let initDecl = member.decl.as(InitializerDeclSyntax.self),
                        isEffectivelyPublicInit(
                            initModifiers: initDecl.modifiers,
                            extensionModifiers: node.modifiers
                        )
                    else { return nil }
                    return Lint.Rule.Site(initDecl.initKeyword)
                }
            }
        }
    }
#endif
