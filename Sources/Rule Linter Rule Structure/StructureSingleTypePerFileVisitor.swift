internal import Cardinal
public import Lint
internal import Lint_Rule_Scope
internal import Rule_Definitions
internal import SwiftSyntax

extension Lint.Rule {
    public static let `single type per file` = Lint.Rule(
        .`single type per file`,
        repair: { source in structureSingleTypePerFileRepair(source) }
    ) { source in
        let path = source.file.name.id
        for excluded in ["Tests", "Experiments", "Examples"] {
            if path == excluded
                || path.hasPrefix("\(excluded)/")
                || path.contains("/\(excluded)/")
            {
                return []
            }
        }
        return StructureSingleTypePerFileVisitor().matches(in: source.tree)
    }
}

internal struct StructureSingleTypePerFileVisitor {}

extension StructureSingleTypePerFileVisitor {

    func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
        var types: [(node: Syntax, position: AbsolutePosition)] = []
        Lint.Syntax.walk(in: tree) { node in
            if let clause = node.as(IfConfigClauseSyntax.self),
                let clauses = clause.parent?.as(IfConfigClauseListSyntax.self), clauses.first?.id != clause.id
            {
                return .skipChildren
            }
            if let name = Self.typeName(of: node) { types.append((node, name.positionAfterSkippingLeadingTrivia)) }
            return .visitChildren
        }
        var topLevelCount: Cardinal = .zero
        var matches: [Lint.Rule.Site] = []
        for type in types {
            guard counts(type.node) else { continue }
            topLevelCount += .one
            guard topLevelCount > .one else { continue }
            matches.append(Lint.Rule.Site(at: type.position))
        }
        return matches
    }

    private static func typeName(of node: Syntax) -> TokenSyntax? {
        if let declaration = node.as(StructDeclSyntax.self) { return declaration.name }
        if let declaration = node.as(ClassDeclSyntax.self) { return declaration.name }
        if let declaration = node.as(EnumDeclSyntax.self) { return declaration.name }
        if let declaration = node.as(ActorDeclSyntax.self) { return declaration.name }
        if let declaration = node.as(ProtocolDeclSyntax.self) { return declaration.name }
        return nil
    }

    private func counts(_ node: Syntax) -> Swift::Bool {
        guard structureIsFileSignificant(node) else { return false }
        if let declaration = node.asProtocol((any WithModifiersSyntax).self),
            declaration.modifiers.contains(where: {
                $0.name.tokenKind == .keyword(.private) || $0.name.tokenKind == .keyword(.fileprivate)
            })
        {
            return false
        }
        return true
    }

}
