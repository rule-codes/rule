public import Lint
internal import Lint_Rule_Scope
internal import Rule_Definitions
internal import SwiftSyntax

extension Lint.Rule {
    public static let `protocol sentinel under generic front door` = Lint.Rule(.`protocol sentinel under generic front door`) { source in
        StructureProtocolSentinelUnderGenericFrontDoorVisitor().matches(in: source.tree)
    }
}

internal struct StructureProtocolSentinelUnderGenericFrontDoorVisitor {}

private func psgfdHasPublicOrOpen(_ modifiers: DeclModifierListSyntax) -> Swift::Bool {
    for modifier in modifiers {
        switch modifier.name.tokenKind {
        case .keyword(.public), .keyword(.open): return true
        default: continue
        }
    }
    return false
}

private func psgfdLeafIdentifierName(_ type: TypeSyntax) -> Swift::String? {
    if let identifier = type.as(IdentifierTypeSyntax.self) {
        return Lint.Syntax.Identifier.unescaped(identifier.name.text)
    }
    if let member = type.as(MemberTypeSyntax.self) {
        return Lint.Syntax.Identifier.unescaped(member.name.text)
    }
    return nil
}

private func psgfdProtocolSentinelPosition(_ decl: DeclSyntax) -> AbsolutePosition? {
    if let typealiasDecl = decl.as(TypeAliasDeclSyntax.self),
        structureIsProtocolSentinelName(typealiasDecl.name.text)
    {
        return typealiasDecl.name.positionAfterSkippingLeadingTrivia
    }
    if let structDecl = decl.as(StructDeclSyntax.self),
        structureIsProtocolSentinelName(structDecl.name.text)
    {
        return structDecl.name.positionAfterSkippingLeadingTrivia
    }
    if let enumDecl = decl.as(EnumDeclSyntax.self),
        structureIsProtocolSentinelName(enumDecl.name.text)
    {
        return enumDecl.name.positionAfterSkippingLeadingTrivia
    }
    if let classDecl = decl.as(ClassDeclSyntax.self),
        structureIsProtocolSentinelName(classDecl.name.text)
    {
        return classDecl.name.positionAfterSkippingLeadingTrivia
    }
    if let protocolDecl = decl.as(ProtocolDeclSyntax.self),
        structureIsProtocolSentinelName(protocolDecl.name.text)
    {
        return protocolDecl.name.positionAfterSkippingLeadingTrivia
    }
    return nil
}

extension StructureProtocolSentinelUnderGenericFrontDoorVisitor {

    internal func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
        let aliases = Lint.Syntax.collect(
            TypeAliasDeclSyntax.self,
            in: tree,
            where: { node in
                node.genericParameterClause != nil && psgfdHasPublicOrOpen(node.modifiers)
            }
        )
        let frontDoorCarrierNames = Swift::Set(aliases.compactMap { psgfdLeafIdentifierName($0.initializer.value) })
        var matches: [Lint.Rule.Site] = []
        for node in Lint.Syntax.collect(ExtensionDeclSyntax.self, in: tree) {
            guard let carrierName = psgfdLeafIdentifierName(node.extendedType),
                frontDoorCarrierNames.contains(carrierName)
            else { continue }
            for member in node.memberBlock.members {
                guard let position = psgfdProtocolSentinelPosition(member.decl) else { continue }
                matches.append(Lint.Rule.Site(at: position))
            }
        }
        return matches
    }
}
