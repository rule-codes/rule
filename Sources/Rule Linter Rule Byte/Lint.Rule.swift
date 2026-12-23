#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `byte conforms to arithmetic protocol` = Lint.Rule(
            .`byte conforms to arithmetic protocol`,
            default: .error
        ) { source in
            var matches: [Lint.Rule.Site] = []
            Lint.Syntax.walk(in: source.tree) { node in
                let inheritance: InheritanceClauseSyntax? =
                    if let ext = node.as(ExtensionDeclSyntax.self), extensionIsOnByte(ext.extendedType) {
                        ext.inheritanceClause
                    } else if let decl = node.as(StructDeclSyntax.self),
                        Lint.Syntax.Identifier.unescaped(decl.name.text) == "Byte"
                    {
                        decl.inheritanceClause
                    } else {
                        nil
                    }
                if let inheritance {
                    for inherited in inheritance.inheritedTypes where arithmeticProtocolLeafName(inherited.type) != nil {
                        matches.append(Lint.Rule.Site(inherited))
                    }
                }
                return .visitChildren
            }
            return matches
        }
    }

    private let byteArithmeticProtocolNames: Swift::Set<Swift::String> = [
        "AdditiveArithmetic",
        "Numeric",
        "SignedNumeric",
        "BinaryInteger",
        "FixedWidthInteger",
        "SignedInteger",
        "UnsignedInteger",
        "Strideable",
    ]

    internal func extensionIsOnByte(_ type: TypeSyntax) -> Swift::Bool {
        if let identifier = type.as(IdentifierTypeSyntax.self) {
            return Lint.Syntax.Identifier.unescaped(identifier.name.text) == "Byte"
        }
        if let memberType = type.as(MemberTypeSyntax.self) {
            guard Lint.Syntax.Identifier.unescaped(memberType.name.text) == "Byte" else { return false }
            if let base = memberType.baseType.as(IdentifierTypeSyntax.self) {
                return Lint.Syntax.Identifier.unescaped(base.name.text) == "Byte"
            }
            return false
        }
        return false
    }

    private func arithmeticProtocolLeafName(_ type: TypeSyntax) -> Swift::String? {
        if let identifier = type.as(IdentifierTypeSyntax.self) {
            let leaf = Lint.Syntax.Identifier.unescaped(identifier.name.text)
            if byteArithmeticProtocolNames.contains(leaf) {
                return leaf
            }
            return nil
        }
        if let memberType = type.as(MemberTypeSyntax.self) {
            let leaf = Lint.Syntax.Identifier.unescaped(memberType.name.text)
            if byteArithmeticProtocolNames.contains(leaf) {
                return leaf
            }
            return nil
        }
        return nil
    }

    extension Lint.Rule {
        public static let `uint8 ascii extension` = Lint.Rule(.`uint8 ascii extension`) { source in
            Lint.Syntax.collect(ExtensionDeclSyntax.self, in: source.tree).compactMap { node -> Lint.Rule.Site? in
                guard
                    extensionExtendsUInt8DotASCII(node.extendedType)
                        || (extensionIsOnUInt8(node.extendedType)
                            && memberBlockDeclaresAsciiNamespaceMember(node.memberBlock))
                else { return nil }
                return Lint.Rule.Site(node.extensionKeyword)
            }
        }
    }

    private func extensionExtendsUInt8DotASCII(_ type: TypeSyntax) -> Swift::Bool {
        guard let memberType = type.as(MemberTypeSyntax.self) else { return false }
        let trailing = Lint.Syntax.Identifier.unescaped(memberType.name.text)
        guard trailing == "ASCII" else { return false }
        if let identifier = memberType.baseType.as(IdentifierTypeSyntax.self) {
            return Lint.Syntax.Identifier.unescaped(identifier.name.text) == "UInt8"
        }
        if let nestedMember = memberType.baseType.as(MemberTypeSyntax.self) {
            let nestedTrailing = Lint.Syntax.Identifier.unescaped(nestedMember.name.text)
            guard nestedTrailing == "UInt8" else { return false }
            if let swiftBase = nestedMember.baseType.as(IdentifierTypeSyntax.self) {
                return Lint.Syntax.Identifier.unescaped(swiftBase.name.text) == "Swift"
            }
            return false
        }
        return false
    }

    private func memberBlockDeclaresAsciiNamespaceMember(_ block: MemberBlockSyntax) -> Swift::Bool {
        for member in block.members {
            if let variable = member.decl.as(VariableDeclSyntax.self) {
                for binding in variable.bindings {
                    guard let pattern = binding.pattern.as(IdentifierPatternSyntax.self) else {
                        continue
                    }
                    if Lint.Syntax.Identifier.unescaped(pattern.identifier.text) == "ascii" {
                        return true
                    }
                }
            }
            if let function = member.decl.as(FunctionDeclSyntax.self) {
                if Lint.Syntax.Identifier.unescaped(function.name.text) == "ascii" {
                    return true
                }
            }
            if let nested = Lint.Scope.Declaration.nominal(member.decl), Lint.Syntax.Identifier.unescaped(nested.name.text) == "ASCII" {
                return true
            }
            if let alias = member.decl.as(TypeAliasDeclSyntax.self) {
                if Lint.Syntax.Identifier.unescaped(alias.name.text) == "ASCII" {
                    return true
                }
            }
        }
        return false
    }

    extension Lint.Rule {
        public static let `uint8 conforms to byte protocol` = Lint.Rule(.`uint8 conforms to byte protocol`, default: .error) { source in
            Lint.Syntax.collect(ExtensionDeclSyntax.self, in: source.tree).compactMap { node -> Lint.Rule.Site? in
                guard let inheritance = node.inheritanceClause,
                    extensionIsOnUInt8(node.extendedType),
                    inheritanceContainsByteProtocol(inheritance)
                else { return nil }
                return Lint.Rule.Site(node.extensionKeyword)
            }
        }
    }

    internal func extensionIsOnUInt8(_ type: TypeSyntax) -> Swift::Bool {
        if let identifier = type.as(IdentifierTypeSyntax.self) {
            return Lint.Syntax.Identifier.unescaped(identifier.name.text) == "UInt8"
        }
        if let memberType = type.as(MemberTypeSyntax.self) {
            let leaf = Lint.Syntax.Identifier.unescaped(memberType.name.text)
            guard leaf == "UInt8" else { return false }
            if let base = memberType.baseType.as(IdentifierTypeSyntax.self) {
                return Lint.Syntax.Identifier.unescaped(base.name.text) == "Swift"
            }
            return false
        }
        return false
    }

    private func inheritanceContainsByteProtocol(_ clause: InheritanceClauseSyntax) -> Swift::Bool {
        for inherited in clause.inheritedTypes {
            if byteTypeIsByteProtocol(inherited.type) {
                return true
            }
        }
        return false
    }

    internal func byteTypeIsByteProtocol(_ type: TypeSyntax) -> Swift::Bool {
        guard let memberType = type.as(MemberTypeSyntax.self) else { return false }
        let trailingName = Lint.Syntax.Identifier.unescaped(memberType.name.text)
        guard trailingName == "Protocol" else { return false }
        if let identifier = memberType.baseType.as(IdentifierTypeSyntax.self) {
            return Lint.Syntax.Identifier.unescaped(identifier.name.text) == "Byte"
        }
        if let nestedMember = memberType.baseType.as(MemberTypeSyntax.self) {
            return Lint.Syntax.Identifier.unescaped(nestedMember.name.text) == "Byte"
        }
        return false
    }
#endif
