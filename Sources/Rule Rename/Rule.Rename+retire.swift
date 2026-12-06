public import Rule_Model
import SwiftParser
import SwiftSyntax

extension Rule.Rename {
    /// What `retire` did to one file.
    public struct Retirement: Sendable, Hashable {
        /// The file's text with the deleted forwarders gone.
        public let text: Swift.String
        /// The forwarders that no use names, deleted.
        public let deleted: [Rule.Rename.Forwarder]
        /// The forwarders a use still names, kept.
        public let kept: [Rule.Rename.Forwarder]
        /// Whether nothing but imports and comments is left, so the file can go.
        public let empty: Swift.Bool
    }

    /// A file's text with each forwarder deleted whose key is not in `used`: the keys of the sites that the builds
    /// of every user warn at, with every trait on and on every platform. A forwarder a use still names is kept.
    ///
    /// A deleted forwarder goes with its documentation. An extension that held nothing else, and states no
    /// conformance, goes too.
    public static func retire(_ text: Swift.String, keeping used: Swift.Set<Rule.Rename.Forwarder.Key>) -> Retirement {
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

    /// Whether `declaration` is a forwarder to delete; records it either way.
    private func retires(_ declaration: DeclSyntax) -> Swift.Bool {
        guard let forwarder = Rule.Rename.Forwarder.forwarder(declaration, converter: converter) else { return false }
        if used.contains(forwarder.key) {
            kept.append(forwarder)
            return false
        }
        deleted.append(forwarder)
        return true
    }

    /// Whether `declaration` is an extension that the deletions left empty and that states no conformance.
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
