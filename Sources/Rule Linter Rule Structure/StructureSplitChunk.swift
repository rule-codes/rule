#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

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
                chunks.append(.init(Syntax(statement), nesting: nil, unit: false))
                continue
            }
            guard case .decl(let declaration) = statement.item else {
                chunks.append(.init(Syntax(statement), nesting: nil, unit: false))
                continue
            }
            if declaration.is(IfConfigDeclSyntax.self) {
                guard !structureDeclaresType(Syntax(declaration)) else { return .unchanged }
                chunks.append(.init(Syntax(statement), nesting: nil, unit: false))
                continue
            }
            if let modifiers = declaration.asProtocol((any WithModifiersSyntax).self)?.modifiers,
                modifiers.contains(where: { $0.name.tokenKind == .keyword(.private) })
            {
                return .unchanged
            }
            if let name = structureTypeName(declaration) {
                chunks.append(.init(Syntax(statement), nesting: Lint.Syntax.Identifier.unescaped(name), unit: true))
                continue
            }
            guard let extensionDecl = declaration.as(ExtensionDeclSyntax.self) else {
                chunks.append(.init(Syntax(statement), nesting: nil, unit: false))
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
                chunks.append(.init(Syntax(statement), nesting: nil, unit: false))
                continue
            }
            if typed.isEmpty {
                chunks.append(.init(Syntax(statement), nesting: base, unit: false))
                continue
            }
            if members.count == 1 {
                let name = structureTypeName(members[0].decl) ?? ""
                chunks.append(
                    .init(Syntax(statement), nesting: "\(base).\(Lint.Syntax.Identifier.unescaped(name))", unit: true)
                )
                continue
            }
            guard !extensionDecl.memberBlock.members.contains(where: { $0.decl.is(IfConfigDeclSyntax.self) }) else {
                return .unchanged
            }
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
            if !others.isEmpty { chunks.append(.init(Syntax(part(others)), nesting: base, unit: false)) }
            for index in typed {
                let name = structureTypeName(members[index].decl) ?? ""
                chunks.append(
                    .init(
                        Syntax(part([members[index]])),
                        nesting: "\(base).\(Lint.Syntax.Identifier.unescaped(name))",
                        unit: true
                    )
                )
            }
        }
        let units = chunks.indices.filter { chunks[$0].unit }
        guard units.count > 1 else { return .unchanged }
        guard Swift::Set(units.map { chunks[$0].nesting }).count == units.count else { return .unchanged }

        let path = source.path.portable
        let filename = path.split(separator: "/").last.map(Swift::String.init) ?? path
        let basename = Swift::String(filename.dropLast(".swift".count))
        let directory = path.lastIndex(of: "/").map { Swift::String(path[...$0]) } ?? ""
        let home =
            units.first { chunks[$0].nesting == basename }
            ?? units.first { basename.hasSuffix("." + (chunks[$0].nesting ?? "")) }
            ?? units[0]

        var destination: [Swift::Int] = chunks.indices.map { _ in home }
        let unitByPath = Swift::Dictionary(units.map { (chunks[$0].nesting ?? "", $0) }, uniquingKeysWith: { first, _ in first })
        for index in chunks.indices {
            guard let own = chunks[index].nesting else { continue }
            if chunks[index].unit {
                destination[index] = index
                continue
            }
            let heads = own.indices.reversed().compactMap { own[$0] == "." ? Swift::String(own[..<$0]) : nil }
            if let owner = ([own] + heads).lazy.compactMap({ unitByPath[$0] }).first { destination[index] = owner }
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
            guard let enclosing = chunks[outer].nesting, chunks[outer].hasPrivate else { continue }
            for inner in chunks.indices where destination[inner] != destination[outer] {
                guard let nested = chunks[inner].nesting, nested.hasPrefix(enclosing + ".") else { continue }
                if chunks[outer].opaque || !chunks[outer].privateNames.isDisjoint(with: chunks[inner].names) {
                    return .unchanged
                }
            }
        }

        var edits: [Lint.Rule.Repair.Edit<Path::Path, Swift::String>] = []
        var taken: Swift::Set<Swift::String> = []
        let header = plainImports.isEmpty ? "" : plainImports.joined(separator: "\n") + "\n\n"
        for unit in units where unit != home && destination[unit] == unit {
            let name = Swift::String((chunks[unit].nesting ?? "").filter { $0 != "`" })
            let target = directory + name + ".swift"
            guard structurePathNamesFile(name), !name.contains("/"), target != path,
                taken.insert(target.lowercased()).inserted,
                let created = try? Path::Path(validating: target),
                structureNamesakes(of: created, besides: source.path, in: source).isEmpty
            else { return .unchanged }
            let text = chunks.indices.filter { destination[$0] == unit }.map { chunks[$0].text }.joined()
            var contents = header + structureTrimmedLines(text) + "\n"
            if let condition { contents = condition + "\n" + contents + "#endif\n" }
            edits.append(.create(path: created, contents: contents))
        }
        let whole = Swift::Array(tree.description.utf8)
        let before = Swift::String(decoding: whole[..<list.position.utf8Offset], as: UTF8.self)
        let after = Swift::String(decoding: whole[list.endPosition.utf8Offset...], as: UTF8.self)
        let kept = chunks.indices.filter { destination[$0] == home }.map { chunks[$0].text }.joined()
        return .edits(
            [.rewrite(path: source.path, contents: structureTrimmedLines(before + kept + after) + "\n")] + edits
        )
    }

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

    private struct StructureSplitChunk {
        let text: Swift::String
        let nesting: Swift::String?
        let unit: Swift::Bool
        var names: Swift::Set<Swift::String> = []
        var privateNames: Swift::Set<Swift::String> = []
        var hasPrivate = false
        var opaque = false
        var exposed = false

        init(_ node: Syntax, nesting: Swift::String?, unit: Swift::Bool) {
            self.text = node.description
            self.nesting = nesting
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

    internal func structureTypeName(_ declaration: DeclSyntax) -> Swift::String? {
        Lint.Scope.Declaration.type(declaration)?.name.text
    }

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

    private func structureDeclaresType(_ node: Syntax) -> Swift::Bool {
        Lint.Syntax.contains(
            Syntax.self,
            in: node,
            where: { Lint.Scope.Declaration.type($0) != nil && structureIsFileSignificant($0) }
        )
    }

    private func structureDeclaresConditionalType(_ block: MemberBlockSyntax) -> Swift::Bool {
        block.members.contains { member in
            member.decl.is(IfConfigDeclSyntax.self) && structureDeclaresType(Syntax(member.decl))
        }
    }
#endif
