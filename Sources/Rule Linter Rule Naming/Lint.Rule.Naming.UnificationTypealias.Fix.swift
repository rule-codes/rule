#if Command
    internal import File_System
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftParser
    internal import SwiftSyntax

    internal func namingUnificationTypealiasRepair(_ source: borrowing Lint.Source.Parsed) -> Lint.Rule.Repair.Proposal {
        let visitor = NamingUnificationTypealiasVisitor(index: source.index)
        var aliases: [(name: Swift::String, canonical: TypeSyntax)] = []
        for statement in source.tree.statements {
            guard let alias = statement.item.as(TypeAliasDeclSyntax.self), alias.genericParameterClause == nil,
                NamingUnificationTypealiasVisitor.isInternalFileScope(alias), visitor.reports(alias)
            else { continue }
            aliases.append((Lint.Syntax.Identifier.unescaped(alias.name.text), alias.initializer.value.trimmed))
        }
        guard !aliases.isEmpty else { return .unchanged }

        let own = source.path.portable
        guard let files = namingTargetFiles(of: source) else { return .unchanged }

        let names = Swift::Set(aliases.map(\.name))
        for file in files {
            let declared = namingDeclaredNames(in: file.tree)
            for name in names where declared[name, default: 0] > (file.path == own ? 1 : 0) {
                return .unchanged
            }
        }

        var edits: [Lint.Rule.Repair.Edit<Path::Path, Swift::String>] = []
        for file in files {
            let rewriter = NamingUnificationTypealiasRewriter(aliases: aliases, removing: file.path == own)
            let rewritten = rewriter.visit(file.tree)
            guard rewriter.changed else { continue }
            guard let path = try? Path::Path(validating: file.path) else { return .unchanged }
            edits.append(.rewrite(path: path, contents: rewritten.description))
        }
        return edits.isEmpty ? .unchanged : .edits(edits)
    }

    private func namingDeclaredNames(in tree: SourceFileSyntax) -> [Swift::String: Swift::Int] {
        var counts: [Swift::String: Swift::Int] = [:]
        Lint.Syntax.walk(in: tree) { node in
            let name: TokenSyntax? =
                Lint.Scope.Declaration.type(node)?.name
                ?? node.as(TypeAliasDeclSyntax.self)?.name
                ?? node.as(AssociatedTypeDeclSyntax.self)?.name
                ?? node.as(GenericParameterSyntax.self)?.name
            if let name {
                counts[Lint.Syntax.Identifier.unescaped(name.text), default: 0] += 1
            }
            return .visitChildren
        }
        return counts
    }

    private final class NamingUnificationTypealiasRewriter: SyntaxRewriter {
        let aliases: [Swift::String: TypeSyntax]
        let removing: Swift::Bool
        var changed: Swift::Bool = false

        init(aliases: [(name: Swift::String, canonical: TypeSyntax)], removing: Swift::Bool) {
            self.aliases = Swift::Dictionary(aliases.map { ($0.name, $0.canonical) }, uniquingKeysWith: { first, _ in first })
            self.removing = removing
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: CodeBlockItemListSyntax) -> CodeBlockItemListSyntax {
            let visited = super.visit(node)
            guard removing, node.parent?.is(SourceFileSyntax.self) == true else { return visited }
            let kept = visited.filter { item in
                guard let alias = item.item.as(TypeAliasDeclSyntax.self) else { return true }
                return aliases[Lint.Syntax.Identifier.unescaped(alias.name.text)] == nil
            }
            guard kept.count != visited.count else { return visited }
            changed = true
            var items = Swift::Array(kept)
            if let first = visited.first, let head = items.first, first.id != head.id {
                items[0] = head.with(\.leadingTrivia, first.leadingTrivia)
            }
            return CodeBlockItemListSyntax(items)
        }

        override func visit(_ node: TypeAliasDeclSyntax) -> DeclSyntax {
            guard aliases[Lint.Syntax.Identifier.unescaped(node.name.text)] == nil else { return DeclSyntax(node) }
            return super.visit(node)
        }

        override func visit(_ node: IdentifierTypeSyntax) -> TypeSyntax {
            guard node.genericArgumentClause == nil,
                let canonical = aliases[Lint.Syntax.Identifier.unescaped(node.name.text)]
            else { return super.visit(node) }
            changed = true
            return canonical.with(\.leadingTrivia, node.leadingTrivia).with(\.trailingTrivia, node.trailingTrivia)
        }

        override func visit(_ node: DeclReferenceExprSyntax) -> ExprSyntax {
            guard node.argumentNames == nil,
                let canonical = aliases[Lint.Syntax.Identifier.unescaped(node.baseName.text)],
                node.parent?.as(MemberAccessExprSyntax.self)?.declName.id != node.id
            else { return super.visit(node) }
            let parsed = Parser.parse(source: canonical.description)
            guard let item = parsed.statements.first, case .expr(let expression) = item.item, parsed.statements.count == 1
            else { return super.visit(node) }
            changed = true
            return expression.trimmed.with(\.leadingTrivia, node.leadingTrivia).with(\.trailingTrivia, node.trailingTrivia)
        }
    }

    internal func namingTargetFiles(
        of source: borrowing Lint.Source.Parsed
    ) -> [(path: Swift::String, tree: SourceFileSyntax)]? {
        let own = source.path.portable
        let module = own.split(separator: "/").prefix(2)
        guard module.count == 2, let root = Lint.Rule.Scope.File.root(of: source) else { return nil }
        let directory: File.Directory
        do { directory = try File.Directory(validating: root + "/" + module.joined(separator: "/")) } catch { return nil }
        var files: [(path: Swift::String, tree: SourceFileSyntax)] = [(own, source.tree)]
        for absolute in Lint.Rule.Scope.File.sources(under: directory).sorted() {
            let relative = Swift::String(Swift::String(absolute.map { $0 == "\\" ? "/" : $0 }).dropFirst(root.count + 1))
            guard relative != own else { continue }
            guard let text = Lint.Rule.Scope.File.text(at: root + "/" + relative) else { return nil }
            let tree = Parser.parse(source: text)
            guard !tree.hasError else { return nil }
            files.append((relative, tree))
        }
        return files
    }
#endif
