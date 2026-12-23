public import Lint
internal import Lint_Rule_Scope
internal import Rule_Definitions
internal import SwiftSyntax

extension Lint.Rule {
    public static let `type name capital` = Lint.Rule(
        .`type name capital`
    ) { source in
        let path = source.file.name.id
        guard path.hasPrefix("Sources/") || path.contains("/Sources/") else { return [] }
        return namingTypeNameCapitalSites(in: source.tree)
    }
}

internal func namingTypeNameStartsCapital(_ text: Swift::String) -> Swift::Bool {
    let name = text.filter { $0 != "`" }
    guard let first = name.first(where: { $0 != "_" }) else { return true }
    return first.isUppercase || first.isNumber
}

private func namingTypeNameCapitalSites(in tree: SourceFileSyntax) -> [Lint.Rule.Site] {
    var sites: [Lint.Rule.Site] = []
    Lint.Syntax.walk(in: tree) { node in
        let name: TokenSyntax? =
            if let decl = node.as(StructDeclSyntax.self) {
                decl.name
            } else if let decl = node.as(EnumDeclSyntax.self) {
                decl.name
            } else if let decl = node.as(ClassDeclSyntax.self) {
                decl.name
            } else if let decl = node.as(ActorDeclSyntax.self) {
                decl.name
            } else if let decl = node.as(ProtocolDeclSyntax.self) {
                decl.name
            } else {
                nil
            }
        if let name, !namingTypeNameStartsCapital(name.text) {
            sites.append(Lint.Rule.Site(name, case: "lowercase", ["name": name.text.filter { $0 != "`" }]))
        }
        return .visitChildren
    }
    return sites
}
