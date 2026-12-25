#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {

        public static let `product root type` = Lint.Rule(.`product root type`, suppression: .both) { source in
            guard let target = productRootSourceTarget(of: source.address),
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

    private func productRootSourceTarget(of file: Path::Path) -> Swift::String? {
        let filePath = file.portable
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
            guard let declared = Lint.Scope.Declaration.type(decl),
                declared.modifiers.contains(where: {
                    $0.name.tokenKind == .keyword(.public)
                        || $0.name.tokenKind == .keyword(.open)
                        || $0.name.tokenKind == .keyword(.package)
                })
            else { continue }
            let name = declared.name.text.filter { $0 != "`" }
            guard !productRootAllows(name, in: target) else { continue }
            found.append((declared.name, name))
        }
        return found
    }
#endif
