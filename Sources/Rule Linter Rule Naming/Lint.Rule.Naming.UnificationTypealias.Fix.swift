internal import File_System
internal import Lint
internal import Linter_Rule_Scope
internal import SwiftParser
internal import SwiftSyntax

/// The repair of a reported alias that is internal and declared at file scope: every file of its target writes the
/// canonical type in its place, and the alias goes. Nothing is proposed when a file of the target cannot be read or
/// parsed, or declares another type, alias or generic parameter of the alias's name, which a use may mean instead.
internal func namingUnificationTypealiasRepair(_ source: borrowing Lint.Source.Parsed) -> Lint.Rule.Repair.Proposal {
    let visitor = NamingUnificationTypealiasVisitor(
        source: source.file,
        severity: .warning,
        converter: source.converter,
        index: source.index
    )
    var aliases: [(name: Swift::String, canonical: TypeSyntax)] = []
    for statement in source.tree.statements {
        guard let alias = statement.item.as(TypeAliasDeclSyntax.self), alias.genericParameterClause == nil,
            NamingUnificationTypealiasVisitor.isInternalFileScope(alias), visitor.reports(alias)
        else { continue }
        aliases.append((Lint.Syntax.Identifier.unescaped(alias.name.text), alias.initializer.value.trimmed))
    }
    guard !aliases.isEmpty else { return .unchanged }

    let own = source.path.underlying
    guard let files = namingTargetFiles(of: source) else { return .unchanged }

    let names = Swift::Set(aliases.map(\.name))
    for file in files {
        let declared = NamingDeclaredNames(viewMode: .sourceAccurate)
        declared.walk(file.tree)
        for name in names where declared.counts[name, default: 0] > (file.path == own ? 1 : 0) {
            return .unchanged
        }
    }

    var edits: [Lint.Rule.Repair.Edit] = []
    for file in files {
        let rewriter = NamingUnificationTypealiasRewriter(aliases: aliases, removing: file.path == own)
        let rewritten = rewriter.visit(file.tree)
        guard rewriter.changed else { continue }
        edits.append(.rewrite(path: Lint.Source.Path(file.path), contents: rewritten.description))
    }
    return edits.isEmpty ? .unchanged : .edits(edits)
}

/// How often each name is declared as a type, an alias, an associated type or a generic parameter.
private final class NamingDeclaredNames: SyntaxVisitor {
    var counts: [Swift::String: Swift::Int] = [:]

    private func count(_ token: TokenSyntax) {
        counts[Lint.Syntax.Identifier.unescaped(token.text), default: 0] += 1
    }

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        count(node.name)
        return .visitChildren
    }
    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        count(node.name)
        return .visitChildren
    }
    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        count(node.name)
        return .visitChildren
    }
    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
        count(node.name)
        return .visitChildren
    }
    override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
        count(node.name)
        return .visitChildren
    }
    override func visit(_ node: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind {
        count(node.name)
        return .visitChildren
    }
    override func visit(_ node: AssociatedTypeDeclSyntax) -> SyntaxVisitorContinueKind {
        count(node.name)
        return .visitChildren
    }
    override func visit(_ node: GenericParameterSyntax) -> SyntaxVisitorContinueKind {
        count(node.name)
        return .visitChildren
    }
}

/// Each unqualified use of an alias spelled as its canonical type; the aliases themselves go when `removing`.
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
        // What led the file (a header, its first line) stays at its head.
        if let first = visited.first, let head = items.first, first.id != head.id {
            items[0] = head.with(\.leadingTrivia, first.leadingTrivia)
        }
        return CodeBlockItemListSyntax(items)
    }

    override func visit(_ node: TypeAliasDeclSyntax) -> DeclSyntax {
        // An alias being removed is no use of itself; any other alias's value may use one.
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

/// Every file of the target `source` is in, `source` first, each parsed, as the package's folder holds them; `nil` when
/// the package's root is not known or a file cannot be read or parsed.
internal func namingTargetFiles(
    of source: borrowing Lint.Source.Parsed
) -> [(path: Swift::String, tree: SourceFileSyntax)]? {
    let own = source.path.underlying
    let module = own.split(separator: "/").prefix(2)
    guard module.count == 2, let root = Lint.Scope.File.root(of: source),
        let directory = try? File.Directory(validating: root + "/" + module.joined(separator: "/"))
    else { return nil }
    var files: [(path: Swift::String, tree: SourceFileSyntax)] = [(own, source.tree)]
    for absolute in Lint.Scope.File.sources(under: directory).sorted() {
        let relative = Swift::String(Swift::String(absolute.map { $0 == "\\" ? "/" : $0 }).dropFirst(root.count + 1))
        guard relative != own else { continue }
        guard let text = Lint.Scope.File.text(at: root + "/" + relative) else { return nil }
        let tree = Parser.parse(source: text)
        guard !tree.hasError else { return nil }
        files.append((relative, tree))
    }
    return files
}
