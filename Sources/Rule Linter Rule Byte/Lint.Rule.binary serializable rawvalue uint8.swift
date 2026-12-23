public import Lint
internal import Lint_Rule_Scope
internal import Rule_Definitions
internal import SwiftSyntax

extension Lint.Rule {
    public static let `binary serializable rawvalue uint8` = Lint.Rule(.`binary serializable rawvalue uint8`) { source in
        var conforming: Swift::Set<Swift::String> = []
        var rawValues: [(path: Swift::String, position: AbsolutePosition)] = []
        Lint.Syntax.walk(in: source.tree) { node in
            if let type = byteNominalType(node) {
                let path = byteNominalPath(of: node).joined(separator: ".")
                if let inheritance = type.inheritance, inheritanceContainsSerializableLikeProtocol(inheritance) {
                    conforming.insert(path)
                }
                rawValues += byteRawValueUInt8Positions(in: type.members).map { (path, $0) }
            } else if let node = node.as(ExtensionDeclSyntax.self),
                let inheritance = node.inheritanceClause,
                inheritanceContainsSerializableLikeProtocol(inheritance),
                let typeName = byteExtensionExtendedLeafName(node.extendedType)
            {
                conforming.insert(typeName)
            }
            return .visitChildren
        }
        return rawValues.filter { conforming.contains($0.path) }.map { Lint.Rule.Site(at: $0.position) }
    }
}

private func byteNominalType(_ node: Syntax) -> (inheritance: InheritanceClauseSyntax?, members: MemberBlockSyntax)? {
    if let node = node.as(StructDeclSyntax.self) { return (node.inheritanceClause, node.memberBlock) }
    if let node = node.as(EnumDeclSyntax.self) { return (node.inheritanceClause, node.memberBlock) }
    if let node = node.as(ClassDeclSyntax.self) { return (node.inheritanceClause, node.memberBlock) }
    if let node = node.as(ActorDeclSyntax.self) { return (node.inheritanceClause, node.memberBlock) }
    return nil
}

private func byteNominalPath(of node: Syntax) -> [Swift::String] {
    var path: [Swift::String] = []
    var current: Syntax? = node
    while let candidate = current {
        let name =
            candidate.as(StructDeclSyntax.self)?.name ?? candidate.as(EnumDeclSyntax.self)?.name
            ?? candidate.as(ClassDeclSyntax.self)?.name ?? candidate.as(ActorDeclSyntax.self)?.name
        if let name { path.insert(Lint.Syntax.Identifier.unescaped(name.text), at: 0) }
        current = candidate.parent
    }
    return path
}

private func byteRawValueUInt8Positions(in members: MemberBlockSyntax) -> [AbsolutePosition] {
    var positions: [AbsolutePosition] = []
    for member in members.members {
        guard let variable = member.decl.as(VariableDeclSyntax.self) else { continue }
        for binding in variable.bindings {
            guard let pattern = binding.pattern.as(IdentifierPatternSyntax.self),
                Lint.Syntax.Identifier.unescaped(pattern.identifier.text) == "rawValue",
                let typeAnnotation = binding.typeAnnotation,
                byteTypeAnnotationIsUInt8(typeAnnotation.type)
            else { continue }
            positions.append(pattern.identifier.positionAfterSkippingLeadingTrivia)
        }
    }
    return positions
}

internal func byteTypeAnnotationIsUInt8(_ type: TypeSyntax) -> Swift::Bool {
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

internal func inheritanceContainsSerializableLikeProtocol(
    _ clause: InheritanceClauseSyntax
)
    -> Swift::Bool
{
    for inherited in clause.inheritedTypes {
        if byteTypeIsSerializableLike(inherited.type) {
            return true
        }
    }
    return false
}

internal func byteTypeIsSerializableLike(_ type: TypeSyntax) -> Swift::Bool {
    guard let memberType = type.as(MemberTypeSyntax.self) else { return false }
    let trailingName = Lint.Syntax.Identifier.unescaped(memberType.name.text)
    guard trailingName == "Serializable" || trailingName == "Parseable" else { return false }
    if let identifier = memberType.baseType.as(IdentifierTypeSyntax.self) {
        return Lint.Syntax.Identifier.unescaped(identifier.name.text) == "Binary"
    }
    if let nestedMember = memberType.baseType.as(MemberTypeSyntax.self) {
        return Lint.Syntax.Identifier.unescaped(nestedMember.name.text) == "Binary"
    }
    return false
}

internal func byteExtensionExtendedLeafName(_ type: TypeSyntax) -> Swift::String? {
    if let identifier = type.as(IdentifierTypeSyntax.self) {
        return Lint.Syntax.Identifier.unescaped(identifier.name.text)
    }
    if let memberType = type.as(MemberTypeSyntax.self) {
        return Lint.Syntax.Identifier.unescaped(memberType.name.text)
    }
    return nil
}
