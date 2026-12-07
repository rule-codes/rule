internal import Lint
internal import SwiftSyntax

/// The repair of a file that declares more than one type: each type but one goes to a file of its own, named for its
/// nested path, with the file's imports.
///
/// A type is a top-level declaration, or a member of a top-level `extension`. An extension that declares a type next
/// to other members is taken apart: each type gets the extension again around it, and the other members keep theirs.
/// A type's extensions in the file, and those of the types nested in it, go with it. The type the file is named for
/// stays, or else the first; so does every other declaration. A file that is one `#if` block is split inside the
/// block, and each new file states the same condition.
///
/// A new file imports without `public` or `package`. A type that shows something to other modules, with `public`,
/// `open`, `package`, `@usableFromInline` or `@inlinable`, stays when the file has such an import: which of them the
/// new file would need, and which the old file would then no longer use, only the compiler knows, and an import that
/// is `public` for nothing is a warning.
///
/// Nothing is proposed when a split could put a name out of reach or has no one answer: the file has a `fileprivate`
/// declaration, a `private` one at file scope, or a `private extension`; a type would leave a file whose `private`
/// members it names; a type is declared under an inner `#if`; a new file's name is taken.
internal func structureSingleTypePerFileRepair(
    _ source: borrowing Lint.Source.Parsed
) -> Lint.Rule.Repair.Proposal {
    let tree = source.tree
    guard !tree.hasError else { return .unchanged }
    for token in tree.tokens(viewMode: .sourceAccurate) where token.tokenKind == .keyword(.fileprivate) {
        return .unchanged
    }

    var list = tree.statements
    var condition: Swift::String?
    if list.count == 1, let block = list.first?.item.as(IfConfigDeclSyntax.self), block.clauses.count == 1,
        let clause = block.clauses.first, let test = clause.condition,
        case .statements(let inner)? = clause.elements
    {
        list = inner
        condition = "\(clause.poundKeyword.text) \(test.trimmedDescription)"
    }

    var imports: [Swift::String] = []
    var plainImports: [Swift::String] = []
    var chunks: [StructureSplitChunk] = []
    for statement in list {
        if statement.item.is(ImportDeclSyntax.self) || structureIsConditionalImport(statement) {
            let commented = statement.leadingTrivia.description.contains("swift-linter:")
            imports.append(commented ? structureTrimmedLines(statement.description) : statement.trimmedDescription)
            let exported =
                statement.item.as(ImportDeclSyntax.self)?.attributes.contains {
                    $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "_exported"
                } ?? false
            if !exported {
                let plain = StructurePlainImportRewriter().rewrite(Syntax(statement))
                plainImports.append(commented ? structureTrimmedLines(plain.description) : plain.trimmedDescription)
            }
            chunks.append(.init(Syntax(statement), path: nil, unit: false))
            continue
        }
        guard case .decl(let declaration) = statement.item else {
            chunks.append(.init(Syntax(statement), path: nil, unit: false))
            continue
        }
        if declaration.is(IfConfigDeclSyntax.self) {
            guard !structureDeclaresType(Syntax(declaration)) else { return .unchanged }
            chunks.append(.init(Syntax(statement), path: nil, unit: false))
            continue
        }
        if let modifiers = declaration.asProtocol((any WithModifiersSyntax).self)?.modifiers,
            modifiers.contains(where: { $0.name.tokenKind == .keyword(.private) })
        {
            return .unchanged
        }
        if let name = structureTypeName(declaration) {
            chunks.append(.init(Syntax(statement), path: Lint.Syntax.Identifier.unescaped(name), unit: true))
            continue
        }
        guard let extensionDecl = declaration.as(ExtensionDeclSyntax.self) else {
            chunks.append(.init(Syntax(statement), path: nil, unit: false))
            continue
        }
        guard !structureDeclaresConditionalType(extensionDecl.memberBlock) else { return .unchanged }
        let members = Swift::Array(extensionDecl.memberBlock.members)
        let typed = members.indices.filter { index in
            guard structureIsFileSignificant(members[index].decl),
                let modifiers = members[index].decl.asProtocol((any WithModifiersSyntax).self)?.modifiers,
                !modifiers.contains(where: { $0.name.tokenKind == .keyword(.private) })
            else { return false }
            return structureTypeName(members[index].decl) != nil
        }
        guard let base = structureDottedName(of: extensionDecl.extendedType) else {
            guard typed.isEmpty else { return .unchanged }
            chunks.append(.init(Syntax(statement), path: nil, unit: false))
            continue
        }
        if typed.isEmpty {
            chunks.append(.init(Syntax(statement), path: base, unit: false))
            continue
        }
        if members.count == 1 {
            let name = structureTypeName(members[0].decl) ?? ""
            chunks.append(
                .init(Syntax(statement), path: "\(base).\(Lint.Syntax.Identifier.unescaped(name))", unit: true)
            )
            continue
        }
        guard !extensionDecl.memberBlock.members.contains(where: { $0.decl.is(IfConfigDeclSyntax.self) }) else {
            return .unchanged
        }
        // The conformances of the extension are declared once: by its first piece, which is the other members when
        // there are any. A later piece states the extension again without them (rule#36).
        var first = true
        func part(_ kept: [MemberBlockItemSyntax]) -> CodeBlockItemSyntax {
            var block = extensionDecl.memberBlock.with(\.members, MemberBlockItemListSyntax(kept))
            block.rightBrace = block.rightBrace.with(\.leadingTrivia, .newline)
            var piece = extensionDecl.with(\.memberBlock, block)
            if !first {
                piece = piece.with(\.leadingTrivia, .newlines(2))
                if let inheritance = piece.inheritanceClause {
                    let trailing = inheritance.trailingTrivia
                    piece = piece.with(\.inheritanceClause, nil)
                    piece.extendedType = piece.extendedType.with(\.trailingTrivia, trailing)
                }
            }
            first = false
            return statement.with(\.item, .decl(DeclSyntax(piece)))
        }
        let others = members.indices.filter { !typed.contains($0) }.map { members[$0] }
        if !others.isEmpty { chunks.append(.init(Syntax(part(others)), path: base, unit: false)) }
        for index in typed {
            let name = structureTypeName(members[index].decl) ?? ""
            chunks.append(
                .init(
                    Syntax(part([members[index]])),
                    path: "\(base).\(Lint.Syntax.Identifier.unescaped(name))",
                    unit: true
                )
            )
        }
    }
    let units = chunks.indices.filter { chunks[$0].unit }
    guard units.count > 1 else { return .unchanged }
    guard Swift::Set(units.map { chunks[$0].path }).count == units.count else { return .unchanged }

    let path = source.path.underlying
    let filename = path.split(separator: "/").last.map(Swift::String.init) ?? path
    let basename = Swift::String(filename.dropLast(".swift".count))
    let directory = path.lastIndex(of: "/").map { Swift::String(path[...$0]) } ?? ""
    let home =
        units.first { chunks[$0].path == basename }
        ?? units.first { basename.hasSuffix("." + (chunks[$0].path ?? "")) }
        ?? units[0]

    var destination: [Swift::Int] = chunks.indices.map { _ in home }
    for index in chunks.indices {
        guard let own = chunks[index].path else { continue }
        if chunks[index].unit {
            destination[index] = index
            continue
        }
        let owner =
            units
            .filter { own == chunks[$0].path || own.hasPrefix((chunks[$0].path ?? "") + ".") }
            .max { (chunks[$0].path ?? "").count < (chunks[$1].path ?? "").count }
        if let owner { destination[index] = owner }
    }

    let leveled = imports != plainImports
    if leveled {
        for unit in units where unit != home {
            guard chunks.indices.contains(where: { destination[$0] == unit && chunks[$0].exposed }) else { continue }
            for index in chunks.indices where destination[index] == unit { destination[index] = home }
        }
    }
    guard destination.contains(where: { $0 != home }) else { return .unchanged }

    for outer in chunks.indices {
        guard let enclosing = chunks[outer].path, chunks[outer].hasPrivate else { continue }
        for inner in chunks.indices where destination[inner] != destination[outer] {
            guard let nested = chunks[inner].path, nested.hasPrefix(enclosing + ".") else { continue }
            if chunks[outer].opaque || !chunks[outer].privateNames.isDisjoint(with: chunks[inner].names) {
                return .unchanged
            }
        }
    }

    var edits: [Lint.Rule.Repair.Edit] = []
    var taken: Swift::Set<Swift::String> = []
    let header = plainImports.isEmpty ? "" : plainImports.joined(separator: "\n") + "\n\n"
    for unit in units where unit != home && destination[unit] == unit {
        let name = Swift::String((chunks[unit].path ?? "").filter { $0 != "`" })
        let target = directory + name + ".swift"
        guard structurePathNamesFile(name), !name.contains("/"), target != path,
            taken.insert(target.lowercased()).inserted,
            structurePathIsFree(target, besides: path, in: source.index)
        else { return .unchanged }
        let text = chunks.indices.filter { destination[$0] == unit }.map { chunks[$0].text }.joined()
        var contents = header + structureTrimmedLines(text) + "\n"
        if let condition { contents = condition + "\n" + contents + "#endif\n" }
        edits.append(.create(path: Lint.Source.Path(target), contents: contents))
    }
    let whole = Swift::Array(tree.description.utf8)
    let before = Swift::String(decoding: whole[..<list.position.utf8Offset], as: UTF8.self)
    let after = Swift::String(decoding: whole[list.endPosition.utf8Offset...], as: UTF8.self)
    let kept = chunks.indices.filter { destination[$0] == home }.map { chunks[$0].text }.joined()
    return .edits(
        [.rewrite(path: source.path, contents: structureTrimmedLines(before + kept + after) + "\n")] + edits
    )
}

/// Spells each import without `public` or `package`: the import of a file that shows nothing to other modules.
private final class StructurePlainImportRewriter: SyntaxRewriter {
    override func visit(_ node: ImportDeclSyntax) -> DeclSyntax {
        let kept = node.modifiers.filter {
            $0.name.tokenKind != .keyword(.public) && $0.name.tokenKind != .keyword(.package)
        }
        guard kept.count != node.modifiers.count else { return DeclSyntax(node) }
        var plain = node.with(\.modifiers, kept)
        if kept.isEmpty { plain.importKeyword = plain.importKeyword.with(\.leadingTrivia, node.leadingTrivia) }
        return DeclSyntax(plain)
    }
}

/// One piece of a file being split: a statement, or a part of an `extension` taken apart.
private struct StructureSplitChunk {
    let text: Swift::String
    /// The dotted path of the type the piece declares or extends.
    let path: Swift::String?
    /// Whether the piece declares a type.
    let unit: Swift::Bool
    /// Every identifier the piece spells.
    var names: Swift::Set<Swift::String> = []
    /// The names of the `private` declarations in the piece.
    var privateNames: Swift::Set<Swift::String> = []
    var hasPrivate = false
    /// A `private` declaration that code can use without its name: an initializer or a subscript.
    var opaque = false
    /// The piece declares something other modules or inlined code can see, so it can need a `public import`.
    var exposed = false

    init(_ node: Syntax, path: Swift::String?, unit: Swift::Bool) {
        self.text = node.description
        self.path = path
        self.unit = unit
        for token in node.tokens(viewMode: .sourceAccurate) {
            switch token.tokenKind {
            case .keyword(.public), .keyword(.open), .keyword(.package): exposed = true

            case .identifier("usableFromInline"), .identifier("inlinable"), .identifier("_alwaysEmitIntoClient"),
                .identifier("backDeployed"), .identifier("_spi"):
                if token.previousToken(viewMode: .sourceAccurate)?.tokenKind == .atSign { exposed = true }

            default: break
            }
            if case .identifier(let name) = token.tokenKind { names.insert(Lint.Syntax.Identifier.unescaped(name)) }
            guard token.tokenKind == .keyword(.private),
                let modifier = token.parent?.as(DeclModifierSyntax.self),
                let declaration = modifier.parent?.parent
            else { continue }
            hasPrivate = true
            if let d = declaration.as(FunctionDeclSyntax.self) {
                privateNames.insert(Lint.Syntax.Identifier.unescaped(d.name.text))
            } else if let d = declaration.as(VariableDeclSyntax.self) {
                for binding in d.bindings {
                    guard let pattern = binding.pattern.as(IdentifierPatternSyntax.self) else {
                        opaque = true
                        continue
                    }
                    privateNames.insert(Lint.Syntax.Identifier.unescaped(pattern.identifier.text))
                }
            } else if let d = declaration.as(TypeAliasDeclSyntax.self) {
                privateNames.insert(Lint.Syntax.Identifier.unescaped(d.name.text))
            } else if let name = declaration.as(DeclSyntax.self).flatMap(structureTypeName) {
                privateNames.insert(Lint.Syntax.Identifier.unescaped(name))
            } else {
                opaque = true
            }
        }
    }
}

/// The name of the type `declaration` declares, when it declares one.
internal func structureTypeName(_ declaration: DeclSyntax) -> Swift::String? {
    if let d = declaration.as(StructDeclSyntax.self) { return d.name.text }
    if let d = declaration.as(ClassDeclSyntax.self) { return d.name.text }
    if let d = declaration.as(EnumDeclSyntax.self) { return d.name.text }
    if let d = declaration.as(ActorDeclSyntax.self) { return d.name.text }
    if let d = declaration.as(ProtocolDeclSyntax.self) { return d.name.text }
    return nil
}

/// A top-level `#if` whose every branch holds only imports.
private func structureIsConditionalImport(_ statement: CodeBlockItemSyntax) -> Swift::Bool {
    guard let conditional = statement.item.as(IfConfigDeclSyntax.self) else { return false }
    var found = false
    for clause in conditional.clauses {
        guard let elements = clause.elements else { continue }
        guard case .statements(let statements) = elements else { return false }
        for nested in statements {
            guard nested.item.is(ImportDeclSyntax.self) || structureIsConditionalImport(nested) else { return false }
            found = true
        }
    }
    return found
}

/// Whether a type the rule counts is declared under `node`.
private func structureDeclaresType(_ node: Syntax) -> Swift::Bool {
    final class Finder: SyntaxVisitor {
        var found = false
        override func visitPost(_ node: StructDeclSyntax) { found = found || structureIsFileSignificant(node) }
        override func visitPost(_ node: ClassDeclSyntax) { found = found || structureIsFileSignificant(node) }
        override func visitPost(_ node: EnumDeclSyntax) { found = found || structureIsFileSignificant(node) }
        override func visitPost(_ node: ActorDeclSyntax) { found = found || structureIsFileSignificant(node) }
        override func visitPost(_ node: ProtocolDeclSyntax) { found = found || structureIsFileSignificant(node) }
    }
    let finder = Finder(viewMode: .sourceAccurate)
    finder.walk(node)
    return finder.found
}

/// Whether a member of `block` is a `#if` that declares a type the rule counts.
private func structureDeclaresConditionalType(_ block: MemberBlockSyntax) -> Swift::Bool {
    block.members.contains { member in
        member.decl.is(IfConfigDeclSyntax.self) && structureDeclaresType(Syntax(member.decl))
    }
}
