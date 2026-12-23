public import Lint
internal import Lint_Rule_Scope
internal import Rule_Definitions
internal import SwiftSyntax

extension Lint.Rule {
    public static let `macro expansion short name` = Lint.Rule(
        .`macro expansion short name`
    ) { source in
        var sites: [Lint.Rule.Site] = []
        Lint.Syntax.walk(in: source.tree) { node in
            guard let function = node.as(FunctionDeclSyntax.self),
                let body = namingMacroExpansionShortNameBody(function)
            else { return .visitChildren }
            let finder = NamingMacroExpansionShortNameFinder(viewMode: .sourceAccurate)
            finder.walk(body)
            for finding in finder.matches {
                sites.append(Lint.Rule.Site(finding.literal.openingQuote, case: "short name", ["name": finding.name]))
            }
            return .skipChildren
        }
        return sites
    }
}

private func namingMacroExpansionShortNameBody(_ node: FunctionDeclSyntax) -> CodeBlockSyntax? {
    guard node.name.text == "expansion",
        node.modifiers.contains(where: { $0.name.text == "static" || $0.name.text == "class" }),
        namingMacroExpansionShortNameIsMacroImplementation(node)
    else { return nil }
    return node.body
}

private let namingMacroExpansionShortNameProtocols: Swift::Set<Swift::String> = [
    "AccessorMacro",
    "BodyMacro",
    "CodeItemMacro",
    "DeclarationMacro",
    "ExpressionMacro",
    "ExtensionMacro",
    "MemberAttributeMacro",
    "MemberMacro",
    "PeerMacro",
    "PreambleMacro",
]

private func namingMacroExpansionShortNameIsMacroImplementation(
    _ node: FunctionDeclSyntax
) -> Swift::Bool {
    var current = Syntax(node).parent
    while let candidate = current {
        if let declaration = candidate.as(StructDeclSyntax.self) {
            return namingMacroExpansionShortNameHasMacroConformance(declaration.inheritanceClause)
        }
        if let declaration = candidate.as(EnumDeclSyntax.self) {
            return namingMacroExpansionShortNameHasMacroConformance(declaration.inheritanceClause)
        }
        if let declaration = candidate.as(ClassDeclSyntax.self) {
            return namingMacroExpansionShortNameHasMacroConformance(declaration.inheritanceClause)
        }
        if let declaration = candidate.as(ActorDeclSyntax.self) {
            return namingMacroExpansionShortNameHasMacroConformance(declaration.inheritanceClause)
        }
        if let declaration = candidate.as(ExtensionDeclSyntax.self) {
            return namingMacroExpansionShortNameHasMacroConformance(declaration.inheritanceClause)
        }
        current = candidate.parent
    }
    return false
}

private func namingMacroExpansionShortNameHasMacroConformance(
    _ clause: InheritanceClauseSyntax?
) -> Swift::Bool {
    guard let clause else { return false }
    for inherited in clause.inheritedTypes {
        if let identifier = inherited.type.as(IdentifierTypeSyntax.self),
            namingMacroExpansionShortNameProtocols.contains(identifier.name.text)
        {
            return true
        }
        if let member = inherited.type.as(MemberTypeSyntax.self),
            namingMacroExpansionShortNameProtocols.contains(member.name.text)
        {
            return true
        }
    }
    return false
}
