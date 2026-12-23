#if Command
    package import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Rename {
        package struct Retirement: Sendable, Hashable {
            package let text: Swift.String
            package let deleted: [Rule.Rename.Forwarder]
            package let kept: [Rule.Rename.Forwarder]
            package let empty: Swift.Bool
        }

        package static func retire(_ text: Swift.String, keeping used: Swift.Set<Rule.Rename.Forwarder.Key>) -> Retirement {
            let tree = Parser.parse(source: text)
            let converter = SourceLocationConverter(fileName: "", tree: tree)
            let retirer = Retirer(used: used, converter: converter)
            let rewritten = retirer.rewrite(Syntax(tree))
            guard !retirer.deleted.isEmpty, let file = rewritten.as(SourceFileSyntax.self) else {
                return .init(text: text, deleted: [], kept: retirer.kept, empty: false)
            }
            let empty = file.statements.allSatisfy { $0.item.is(ImportDeclSyntax.self) }
            return .init(text: file.description, deleted: retirer.deleted, kept: retirer.kept, empty: empty)
        }
    }

    private final class Retirer: SyntaxRewriter {
        let used: Swift.Set<Rule.Rename.Forwarder.Key>
        let converter: SourceLocationConverter
        var deleted: [Rule.Rename.Forwarder] = []
        var kept: [Rule.Rename.Forwarder] = []

        init(used: Swift.Set<Rule.Rename.Forwarder.Key>, converter: SourceLocationConverter) {
            self.used = used
            self.converter = converter
            super.init(viewMode: .sourceAccurate)
        }

        private func retires(_ declaration: DeclSyntax) -> Swift.Bool {
            guard let forwarder = Rule.Rename.Forwarder.forwarder(declaration, converter: converter) else { return false }
            if used.contains(forwarder.key) {
                kept.append(forwarder)
                return false
            }
            deleted.append(forwarder)
            return true
        }

        private func emptied(_ declaration: DeclSyntax, before: Swift.Int) -> Swift.Bool {
            guard deleted.count > before, let extensionDecl = declaration.as(ExtensionDeclSyntax.self) else { return false }
            return extensionDecl.inheritanceClause == nil && extensionDecl.memberBlock.members.isEmpty
        }

        override func visit(_ node: MemberBlockItemListSyntax) -> MemberBlockItemListSyntax {
            var items: [MemberBlockItemSyntax] = []
            for item in node {
                let before = deleted.count
                if retires(item.decl) { continue }
                let visited = super.visit(item)
                if emptied(visited.decl, before: before) { continue }
                items.append(visited)
            }
            return MemberBlockItemListSyntax(items)
        }

        override func visit(_ node: CodeBlockItemListSyntax) -> CodeBlockItemListSyntax {
            var items: [CodeBlockItemSyntax] = []
            for item in node {
                let before = deleted.count
                if case .decl(let declaration) = item.item, retires(declaration) { continue }
                let visited = super.visit(item)
                if case .decl(let declaration) = visited.item, emptied(declaration, before: before) { continue }
                items.append(visited)
            }
            return CodeBlockItemListSyntax(items)
        }
    }
#endif
