internal import Byte
internal import File_System
internal import Lint
internal import SwiftParser
internal import SwiftSyntax

internal func structureExtensionFileNamingRepair(
    _ source: borrowing Lint.Source.Parsed
) -> Lint.Rule.Repair.Proposal {
    let path = source.path.underlying
    let filename = path.split(separator: "/").last.map(Swift::String.init) ?? path
    guard filename.hasSuffix(".swift") else { return .unchanged }
    let basename = Swift::String(filename.dropLast(".swift".count))
    guard structureFileNameNestedPathMismatch(basename: filename, tree: source.tree) == nil else { return .unchanged }
    let collector = StructureExtensionFileNamingCollector()
    collector.walk(source.tree)
    let verdict = structureExtensionFileNamingVerdict(basename: basename, collector: collector)
    if let type = collector.declared.first {
        return verdict == .lawful ? .unchanged : structureRename(source, to: type)
    }

    switch verdict {
    case .lawful, .mixed:
        return .unchanged

    case .discriminator(let base):
        guard let discriminator = structureExtensionFileNamingDiscriminator(collector.extensions) else {
            return .unchanged
        }
        return structureRename(source, to: "\(base) where \(discriminator)")

    case .conformance(let base, let conformance?):
        return structureRename(source, to: "\(base)+\(conformance)")

    case .member(let base, let member?):
        return structureRename(source, to: "\(base).`\(member)`")

    case .conformance(let base, nil), .member(let base, nil), .ownFile(let base):
        if let member = collector.statics.first(where: { $0.type == base })?.name {
            return structureRename(source, to: "\(base).`\(member)`")
        }
        if let home = structureSiblingFile(named: base, of: source) {
            return structureMerged(source, into: home)
        }
        return structureRename(source, to: base)
    }
}

// swift-linter:disable:next raw concept
// REASON: package-relative paths as the index keys them, compared whole and by component; Path adds a parse that can fail and its own separator.
internal func structureSiblingFile(
    named basename: Swift::String,
    of source: borrowing Lint.Source.Parsed
) -> Swift::String? {
    let own = source.path.underlying
    let module = own.split(separator: "/").prefix(2)
    guard module.count == 2 else { return nil }
    let filename = basename + ".swift"
    let homes = source.index.imports.keys.filter { other in
        guard other != own else { return false }
        let parts = other.split(separator: "/")
        return parts.prefix(2).elementsEqual(module) && parts.last.map(Swift::String.init) == filename
    }
    return homes.count == 1 ? homes[0] : nil
}

// swift-linter:disable:next raw concept
// REASON: a package-relative path as the index keys it, joined to the root the linter read the file under; Path adds a parse that can fail and its own separator.
internal func structureMerged(
    _ source: borrowing Lint.Source.Parsed,
    into home: Swift::String
) -> Lint.Rule.Repair.Proposal {
    let own = source.path.underlying
    let absolute = source.file.name.path
    guard absolute.hasSuffix(own) else { return .unchanged }
    let root = Swift::String(absolute.dropLast(own.count))
    guard let text = structureFileText(at: root + home) else { return .unchanged }
    let tree = Parser.parse(source: text)
    guard !tree.hasError, !source.tree.hasError else { return .unchanged }
    let privates = structurePrivateNames(Syntax(tree))
    guard structurePrivateNames(Syntax(source.tree)).isDisjoint(with: privates) else { return .unchanged }

    var present: [Swift::String: Swift::String] = [:]
    var lastImport: AbsolutePosition?
    for statement in tree.statements {
        guard let declaration = statement.item.as(ImportDeclSyntax.self) else { continue }
        present[declaration.path.trimmedDescription] = declaration.trimmedDescription
        lastImport = statement.endPositionBeforeTrailingTrivia
    }
    let conditional = structureConditionalImports(Syntax(tree))

    var missing: [Swift::String] = []
    var moved = ""
    for statement in source.tree.statements {
        if let declaration = statement.item.as(ImportDeclSyntax.self) {
            guard !structureTriviaHasComment(statement.leadingTrivia),
                !structureTriviaHasComment(statement.trailingTrivia)
            else { return .unchanged }
            let spelling = declaration.trimmedDescription
            if let existing = present[declaration.path.trimmedDescription] {
                guard existing == spelling else { return .unchanged }
            } else if !missing.contains(spelling) {
                guard conditional.isEmpty else { return .unchanged }
                missing.append(spelling)
            }
            continue
        }
        if let block = statement.item.as(IfConfigDeclSyntax.self) {
            guard structureHoldsOnlyExtensions(block) else { return .unchanged }
            for module in structureConditionalImports(Syntax(block)) {
                guard present[module] == nil, !conditional.contains(module) else { return .unchanged }
            }
            moved += statement.description
            continue
        }
        guard statement.item.is(ExtensionDeclSyntax.self) else { return .unchanged }
        moved += statement.description
    }
    moved += source.tree.endOfFileToken.leadingTrivia.description
    let body = structureTrimmedLines(moved)
    guard !body.isEmpty else { return .unchanged }

    var merged = text
    if !missing.isEmpty {
        let insertion: Swift::String
        let offset: Swift::Int
        if let lastImport {
            insertion = missing.map { "\n" + $0 }.joined()
            offset = lastImport.utf8Offset
        } else {
            insertion = missing.map { $0 + "\n" }.joined() + "\n"
            offset = tree.statements.first?.positionAfterSkippingLeadingTrivia.utf8Offset ?? 0
        }
        let utf8 = Swift::Array(merged.utf8)
        merged =
            Swift::String(decoding: utf8[..<offset], as: UTF8.self) + insertion
            + Swift::String(decoding: utf8[offset...], as: UTF8.self)
    }
    merged = structureTrimmedLines(merged) + "\n\n" + body + "\n"
    return .edits([
        .rewrite(path: Lint.Source.Path(home), contents: merged),
        .delete(path: source.path),
    ])
}

internal func structureHoldsOnlyExtensions(_ block: IfConfigDeclSyntax) -> Swift::Bool {
    for clause in block.clauses {
        guard let elements = clause.elements else { continue }
        guard case .statements(let statements) = elements else { return false }
        for statement in statements {
            if statement.item.is(ExtensionDeclSyntax.self) || statement.item.is(ImportDeclSyntax.self) { continue }
            guard let nested = statement.item.as(IfConfigDeclSyntax.self), structureHoldsOnlyExtensions(nested) else {
                return false
            }
        }
    }
    return true
}

internal func structurePrivateNames(_ node: Syntax) -> Swift::Set<Swift::String> {
    final class Finder: SyntaxAnyVisitor {
        var names: Swift::Set<Swift::String> = []
        override func visitAny(_ node: Syntax) -> SyntaxVisitorContinueKind {
            guard let declaration = node.asProtocol((any WithModifiersSyntax).self),
                declaration.modifiers.contains(where: { modifier in
                    modifier.detail == nil
                        && [.keyword(.private), .keyword(.fileprivate)].contains(modifier.name.tokenKind)
                })
            else { return .visitChildren }
            for name in structureDeclaredNames(node) { names.insert(name) }
            return .visitChildren
        }
    }
    let finder = Finder(viewMode: .sourceAccurate)
    finder.walk(node)
    return finder.names
}

internal func structureDeclaredNames(_ node: Syntax) -> [Swift::String] {
    if let named = node.asProtocol((any NamedDeclSyntax).self) { return [named.name.text] }
    if let function = node.as(FunctionDeclSyntax.self) { return [function.name.text] }
    if let variable = node.as(VariableDeclSyntax.self) {
        return variable.bindings.flatMap { binding in
            binding.pattern.tokens(viewMode: .sourceAccurate).compactMap { token in
                if case .identifier(let text) = token.tokenKind { return text }
                return nil
            }
        }
    }
    if node.is(InitializerDeclSyntax.self) { return ["init"] }
    if node.is(SubscriptDeclSyntax.self) { return ["subscript"] }
    return []
}

internal func structureConditionalImports(_ node: Syntax) -> Swift::Set<Swift::String> {
    final class Finder: SyntaxVisitor {
        var modules: Swift::Set<Swift::String> = []
        var depth = 0
        override func visit(_ node: IfConfigDeclSyntax) -> SyntaxVisitorContinueKind {
            depth += 1
            return .visitChildren
        }
        override func visitPost(_ node: IfConfigDeclSyntax) { depth -= 1 }
        override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
            if depth > 0 { modules.insert(node.path.trimmedDescription) }
            return .skipChildren
        }
    }
    let finder = Finder(viewMode: .sourceAccurate)
    finder.walk(node)
    return finder.modules
}

internal func structureTrimmedLines(_ text: Swift::String) -> Swift::String {
    var lines = text.split(separator: "\n", omittingEmptySubsequences: false)[...]
    while let first = lines.first, first.allSatisfy(\.isWhitespace) { lines = lines.dropFirst() }
    while let last = lines.last, last.allSatisfy(\.isWhitespace) { lines = lines.dropLast() }
    return lines.joined(separator: "\n")
}

internal func structureTriviaHasComment(_ trivia: Trivia) -> Swift::Bool {
    trivia.contains { piece in
        switch piece {
        case .lineComment, .blockComment, .docLineComment, .docBlockComment, .unexpectedText: true
        default: false
        }
    }
}

// swift-linter:disable:next raw concept
// REASON: the path the linter read a file at, as its Source.File carries it; this is where it becomes a File.Path, and no text when it cannot.
internal func structureFileText(at path: Swift::String) -> Swift::String? {
    let parsed: File.Path
    do throws(File.Path.Error) { parsed = try File.Path(path) } catch { return nil }
    let bytes: [Byte]
    do throws(Either<File.System.Read.Full.Error, Never>) {
        bytes = try File(parsed).read.full { (span: Swift::Span<Byte>) -> [Byte] in
            var array: [Byte] = []
            array.reserveCapacity(span.count)
            for index in span.indices { array.append(span[index]) }
            return array
        }
    } catch {
        return nil
    }
    return Swift::String(validating: bytes, as: UTF8.self)
}

internal func structureExtensionFileNamingDiscriminator(_ extensions: [ExtensionDeclSyntax]) -> Swift::String? {
    var clauses: Swift::Set<Swift::String> = []
    for extensionDecl in extensions {
        guard let clause = extensionDecl.genericWhereClause else {
            clauses.insert("")
            continue
        }
        let parts = clause.requirements.map { requirement -> Swift::String in
            switch requirement.requirement {
            case .conformanceRequirement(let conformance):
                return conformance.leftType.trimmedDescription + " is " + conformance.rightType.trimmedDescription

            case .sameTypeRequirement(let same):
                return same.leftType.trimmedDescription + " is " + same.rightType.trimmedDescription

            default:
                return "\u{0}"
            }
        }
        clauses.insert(parts.joined(separator: ", "))
    }
    guard clauses.count == 1, let text = clauses.first, !text.isEmpty else { return nil }
    let forbidden: Swift::Set<Swift::Character> = ["<", ">", ":", "\"", "/", "\\", "|", "?", "*", "\u{0}", "\n"]
    guard !text.contains(where: { forbidden.contains($0) }) else { return nil }
    return text
}
