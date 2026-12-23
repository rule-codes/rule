public import Lint
internal import Rule_Definitions
internal import SwiftSyntax

extension Lint.Rule {

    public static let `product root type` = Lint.Rule(.`product root type`, suppression: .both) { source in
        guard let target = productRootSourceTarget(of: source.file.name.id),
            !target.hasSuffix("Test Support"),
            !target.split(separator: " ").contains(where: {
                $0 == "Macro" || $0 == "Macros" || $0 == "Plugin" || $0 == "Plugins"
            })
        else {
            return []
        }
        return productRootTypes(in: source.tree.statements, target: target).map { declared in
            Lint.Rule.Site(declared.token, found: "`\(target)` declares bare top-level type `\(declared.name)`.")
        }
    }
}

private func productRootSourceTarget(of filePath: Swift::String) -> Swift::String? {
    let parts = filePath.split(separator: "/", omittingEmptySubsequences: true)
    guard let index = parts.firstIndex(of: "Sources") else { return nil }
    let next = parts.index(after: index)
    guard next < parts.index(before: parts.endIndex) else { return nil }
    return Swift::String(parts[next])
}

private func productRootAllows(_ name: Swift::String, in target: Swift::String) -> Swift::Bool {
    if name.hasPrefix("_") { return true }
    let candidate = name.filter { $0 != "_" && $0 != "`" }.lowercased()
    let words = target.split(separator: " ").map { $0.lowercased() }
    var prefix = ""
    for word in words {
        prefix += word
        if candidate == prefix { return true }
    }
    return false
}

private func productRootTypes(
    in statements: CodeBlockItemListSyntax,
    target: Swift::String
) -> [(token: TokenSyntax, name: Swift::String)] {
    var found: [(token: TokenSyntax, name: Swift::String)] = []
    for statement in statements {
        guard let decl = statement.item.as(DeclSyntax.self) else { continue }
        if let conditional = decl.as(IfConfigDeclSyntax.self) {
            for clause in conditional.clauses {
                if case .statements(let nested) = clause.elements {
                    found += productRootTypes(in: nested, target: target)
                }
            }
            continue
        }
        let declared: (token: TokenSyntax, modifiers: DeclModifierListSyntax)? =
            if let node = decl.as(StructDeclSyntax.self) {
                (node.name, node.modifiers)
            } else if let node = decl.as(EnumDeclSyntax.self) {
                (node.name, node.modifiers)
            } else if let node = decl.as(ClassDeclSyntax.self) {
                (node.name, node.modifiers)
            } else if let node = decl.as(ActorDeclSyntax.self) {
                (node.name, node.modifiers)
            } else if let node = decl.as(ProtocolDeclSyntax.self) {
                (node.name, node.modifiers)
            } else {
                nil
            }
        guard let declared,
            declared.modifiers.contains(where: {
                $0.name.tokenKind == .keyword(.public)
                    || $0.name.tokenKind == .keyword(.open)
                    || $0.name.tokenKind == .keyword(.package)
            })
        else { continue }
        let name = declared.token.text.filter { $0 != "`" }
        guard !productRootAllows(name, in: target) else { continue }
        found.append((declared.token, name))
    }
    return found
}
