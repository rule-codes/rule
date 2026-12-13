public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `byte conforms to arithmetic protocol` = Lint.Rule(
        id: "byte conforms to arithmetic protocol",
        default: .error,
        controls: [
            .init(
                id: "byte conforms to arithmetic protocol Byte",
                source: "extension Byte: AdditiveArithmetic {}",
                path: "Sources/Byte Core/ByteArithmetic.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "byte conforms to arithmetic protocol Sendable",
                source: "extension Byte: Sendable {}",
                path: "Sources/Byte Core/ByteSendable.swift",
                expectation: .clean
            ),
            .init(
                id: "byte conforms to arithmetic protocol UInt8",
                source: "extension UInt8: AdditiveArithmetic {}",
                path: "Sources/Byte Core/UInt8Arithmetic.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            var matches: [Diagnostic.Record] = []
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
                        matches.append(
                            source.record(
                                at: inherited,
                                severity: severity,
                                identifier: "byte conforms to arithmetic protocol",
                                message: byteConformsToArithmeticMessage
                            )
                        )
                    }
                }
                return .visitChildren
            }
            return matches
        }
    )
}

@usableFromInline
internal let byteConformsToArithmeticMessage: Swift::String =
    "[byte conforms to arithmetic protocol] [API-BYTE-002]: `Byte` MUST "
    + "NOT conform to a stdlib arithmetic protocol. Per the byte-arithmetic "
    + "conformance note v1.0.0, `Byte` carries byte-domain identity, NOT "
    + "arithmetic. Migration paths: (a) if the rawValue participates in "
    + "arithmetic (`- 1`, `* 4`, modular roll-over), keep `rawValue: UInt8` "
    + "and bridge via `.underlying`; (b) if the rawValue is a bit-field / "
    + "kind-tag / opaque byte, retype storage to `Byte` and remove the "
    + "arithmetic conformance."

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
    public static let `uint8 ascii extension` = Lint.Rule(
        id: "uint8 ascii extension",
        default: .warning,
        controls: [
            .init(
                id: "uint8 ascii extension UInt8 namespace",
                source: "extension UInt8 { static var ascii: Self { 0 } }",
                path: "Sources/Byte Core/UInt8ASCII.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "uint8 ascii extension ASCII Code",
                source: "extension ASCII.Code { static let lf: ASCII.Code = 0x0A }",
                path: "Sources/Byte Core/ASCIICode.swift",
                expectation: .clean
            ),
            .init(
                id: "uint8 ascii extension unrelated member",
                source: "extension UInt8 { static var zero: Self { 0 } }",
                path: "Sources/Byte Core/UInt8Zero.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            Lint.Syntax.collect(ExtensionDeclSyntax.self, in: source.tree).compactMap { node -> Diagnostic.Record? in
                guard
                    extensionExtendsUInt8DotASCII(node.extendedType)
                        || (extensionIsOnUInt8(node.extendedType)
                            && memberBlockDeclaresAsciiNamespaceMember(node.memberBlock))
                else { return nil }
                return source.record(
                    at: node.extensionKeyword,
                    severity: severity,
                    identifier: "uint8 ascii extension",
                    message: byteUInt8AsciiExtensionMessage
                )
            }
        }
    )
}

@usableFromInline
internal let byteUInt8AsciiExtensionMessage: Swift::String =
    "[uint8 ascii extension] [API-BYTE-005]: `extension UInt8` declares "
    + "members under the `.ascii` namespace (or extends `UInt8.ASCII` "
    + "directly). The `UInt8+ASCII.swift` wrapper is phased out in Wave 4 "
    + "of the broader L2/L3 byte-typing arc. Migrate consumers to "
    + "`ASCII.Code` substrate (e.g., `ASCII.Code.lf` instead of "
    + "`UInt8.ascii.lf`)."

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
        if let nestedEnum = member.decl.as(EnumDeclSyntax.self) {
            if Lint.Syntax.Identifier.unescaped(nestedEnum.name.text) == "ASCII" {
                return true
            }
        }
        if let nestedStruct = member.decl.as(StructDeclSyntax.self) {
            if Lint.Syntax.Identifier.unescaped(nestedStruct.name.text) == "ASCII" {
                return true
            }
        }
        if let nestedClass = member.decl.as(ClassDeclSyntax.self) {
            if Lint.Syntax.Identifier.unescaped(nestedClass.name.text) == "ASCII" {
                return true
            }
        }
        if let nestedActor = member.decl.as(ActorDeclSyntax.self) {
            if Lint.Syntax.Identifier.unescaped(nestedActor.name.text) == "ASCII" {
                return true
            }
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
    public static let `uint8 conforms to byte protocol` = Lint.Rule(
        id: "uint8 conforms to byte protocol",
        default: .error,
        controls: [
            .init(
                id: "uint8 conforms to byte protocol UInt8",
                source: "extension UInt8: Byte.`Protocol` {}",
                path: "Sources/Byte Core/UInt8Conformance.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "uint8 conforms to byte protocol Sendable",
                source: "extension UInt8: Sendable {}",
                path: "Sources/Byte Core/SendableConformance.swift",
                expectation: .clean
            ),
            .init(
                id: "uint8 conforms to byte protocol Byte",
                source: "extension Byte: Byte.`Protocol` {}",
                path: "Sources/Byte Core/ByteConformance.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            Lint.Syntax.collect(ExtensionDeclSyntax.self, in: source.tree).compactMap { node -> Diagnostic.Record? in
                guard let inheritance = node.inheritanceClause,
                    extensionIsOnUInt8(node.extendedType),
                    inheritanceContainsByteProtocol(inheritance)
                else { return nil }
                return source.record(
                    at: node.extensionKeyword,
                    severity: severity,
                    identifier: "uint8 conforms to byte protocol",
                    message: byteUInt8ConformsToByteProtocolMessage
                )
            }
        }
    )
}

@usableFromInline
internal let byteUInt8ConformsToByteProtocolMessage: Swift::String =
    "[uint8 conforms to byte protocol] [API-BYTE-001]: `UInt8` MUST NOT "
    + "conform to `Byte.\\`Protocol\\``. The stdlib raw arithmetic carrier "
    + "(`UInt8`) and the rule.codes byte-domain twin (`Byte`) are sibling-"
    + "form per the byte-protocol capability-marker note v1.1.0; adding the "
    + "conformance dissolves the separation. Either remove the conformance "
    + "or migrate consumers to `Byte` substrate."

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
