public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `path name grammar` = Lint.Rule.`path name grammar`(words: [])

    /// The rule for code that names directories and files after words of its own, such as the Apple frameworks an app's
    /// adapters are named for: each of `words` reads as one word.
    public static func `path name grammar`(words: Swift::Set<Swift::String>) -> Lint.Rule {
        namingPathGrammarRule(words: words, scope: .directoriesAndFiles)
    }

    /// The rule for a bundle that admits compound type names, as a standard's names are its specification's: a file
    /// name is a type's dotted path, so only directory names are checked.
    public static let `path name grammar of directories` = namingPathGrammarRule(words: [], scope: .directories)
}

internal enum NamingPathGrammarScope {
    case directoriesAndFiles
    case directories
}

internal func namingPathGrammarRule(
    words: Swift::Set<Swift::String>,
    scope: NamingPathGrammarScope
) -> Lint.Rule {
    Lint.Rule(
        id: "path name grammar",
        default: .warning,
        controls: [
            .init(
                id: "path name grammar concatenated directory",
                source: "struct Command {}",
                path: "Sources/InstituteArchitectureCLI/Command.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "path name grammar spaced directory",
                source: "struct Command {}",
                path: "Sources/Institute Architecture CLI/Command.swift",
                expectation: .clean
            ),
            .init(
                id: "path name grammar out of surface",
                source: "struct Command {}",
                path: "Plugins/BadPluginName/Plugin.swift",
                expectation: .clean
            ),
            .init(
                id: "path name grammar file named after its escaped type path",
                source: "extension ISO.`8825` { public enum EncodingRules {} }",
                path: "Sources/ISO 8825/ISO.8825.EncodingRules.swift",
                expectation: .clean
            ),
            .init(
                id: "path name grammar file named after an escaped test suite",
                source: "enum `ISO.8824.GeneralizedTime Tests` {}",
                path: "Tests/ISO 8825 Tests/ISO.8824.GeneralizedTime Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "path name grammar file not named after its escaped type path",
                source: "extension ISO.`8825` { public enum EncodingRules {} }",
                path: "Sources/ISO 8825/ISO.8825.EncodingRules.Parser.swift",
                expectation: scope == .directories ? .clean : .findings(1)
            ),
            .init(
                id: "path name grammar standard library type",
                source: "struct Fixture {}",
                path: "Tests/Random Tests/Swift.RandomNumberGenerator Tests.swift",
                expectation: .clean
            ),
            .init(
                id: "path name grammar compound type file",
                source: "extension ClientHello { enum Error {} }",
                path: "Sources/Handshake/ClientHello.Error.swift",
                expectation: scope == .directories ? .clean : .findings(1)
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            namingPathGrammarFindings(
                source: source.file,
                severity: severity,
                tree: source.tree,
                words: words,
                scope: scope
            )
        },
        repair: { source in namingPathGrammarRepair(source, words: words, scope: scope) }
    )
}

/// The segments of a file's `basename` that read as concatenated words, where the file declares the types at `paths`.
internal func namingPathGrammarCompoundSegments(
    basename: Swift::String,
    paths: Swift::Set<Swift::String>,
    words: Swift::Set<Swift::String>
) -> [Swift::String] {
    var segments = basename.split(separator: ".").map(Swift::String.init)
    if paths.contains(basename) { segments.removeLast() }
    return segments.enumerated().compactMap { index, segment in
        if index > 0, segments[index - 1] == "Swift" { return nil }
        return namingWordIsCompound(segment, words: words) ? segment : nil
    }
}

/// The repair of a file name with a concatenated segment: the file is renamed to the dotted path of the one type it
/// declares, with any `+` or `where` part of its name kept.
///
/// Nothing is proposed for a directory, whose name is a target's; for a file that declares no type or more than one;
/// when the type's own path has a concatenated segment before its last, which only renaming the type clears; or when
/// the new name is taken.
internal func namingPathGrammarRepair(
    _ source: borrowing Lint.Source.Parsed,
    words: Swift::Set<Swift::String>,
    scope: NamingPathGrammarScope
) -> Lint.Rule.Repair.Proposal {
    guard scope == .directoriesAndFiles else { return .unchanged }
    let path = source.path.underlying
    let parts = path.split(separator: "/", omittingEmptySubsequences: true).map(Swift::String.init)
    guard parts.count >= 2, parts.contains(where: { $0 == "Sources" || $0 == "Tests" }),
        let filename = parts.last, filename.hasSuffix(".swift")
    else { return .unchanged }
    var basename = Swift::String(filename.dropLast(".swift".count))
    var suffix = ""
    if let plusIndex = basename.firstIndex(of: "+") {
        suffix = Swift::String(basename[plusIndex...])
        basename = Swift::String(basename[basename.startIndex..<plusIndex])
    }
    if let whereRange = basename.range(of: " where ") {
        suffix = Swift::String(basename[whereRange.lowerBound...]) + suffix
        basename = Swift::String(basename[basename.startIndex..<whereRange.lowerBound])
    }
    let collector = NamingPathGrammarPrimaryTypeCollector()
    collector.walk(source.tree)
    guard collector.declaresPrimaryType, collector.paths.count == 1, let declared = collector.paths.first,
        declared != basename, !declared.contains("/"), !declared.contains(where: \.isWhitespace),
        !namingPathGrammarCompoundSegments(basename: basename, paths: collector.paths, words: words).isEmpty,
        namingPathGrammarCompoundSegments(basename: declared, paths: collector.paths, words: words).isEmpty
    else { return .unchanged }

    let directory = path.lastIndex(of: "/").map { Swift::String(path[...$0]) } ?? ""
    let target = directory + declared + suffix + ".swift"
    let folded = target.lowercased()
    let module = folded.split(separator: "/")
    for other in source.index.imports.keys where other != path {
        let candidate = other.lowercased()
        if candidate == folded { return .unchanged }
        let components = candidate.split(separator: "/")
        if components.prefix(2).elementsEqual(module.prefix(2)), components.last == module.last { return .unchanged }
    }
    return .edits([.move(from: source.path, to: Lint.Source.Path(target))])
}

internal func namingPathGrammarDirectoryIsExempt(_ segment: Swift::String) -> Swift::Bool {
    if segment.hasSuffix(".docc") { return true }
    if segment == ".snapshots" { return true }
    return false
}

internal func namingPathGrammarSnapshotDirectoryIsInvalid(
    _ segment: Swift::String
) -> Swift::Bool {
    guard segment != ".snapshots" else { return false }
    return segment.filter { $0.isLetter }.lowercased() == "snapshots"
}

internal func namingPathGrammarCompoundWords(
    in segment: Swift::String,
    words: Swift::Set<Swift::String>
) -> [Swift::String] {
    segment.split(separator: " ").map(Swift::String.init).filter { namingWordIsCompound($0, words: words) }
}

@usableFromInline
internal func namingPathGrammarDirectoryMessage(
    segment: Swift::String,
    words: [Swift::String]
) -> Swift::String {
    "[path name grammar]: directory '\(segment)' contains concatenated "
        + "word\(words.count == 1 ? "" : "s") "
        + words.map { "'\($0)'" }.joined(separator: ", ")
        + " — directory names use the spaced Nest.Name form "
        + "(e.g. `Institute Architecture CLI`); rename the directory"
}

@usableFromInline
internal func namingPathGrammarSnapshotDirectoryMessage(
    segment: Swift::String
) -> Swift::String {
    "[path name grammar]: snapshot-reference directory '\(segment)' uses a "
        + "noncanonical spelling — rename the directory to `.snapshots`"
}

@usableFromInline
internal func namingPathGrammarBasenameMessage(
    segment: Swift::String,
    basename: Swift::String
) -> Swift::String {
    "[path name grammar]: file name segment '\(segment)' in "
        + "'\(basename).swift' is a concatenated compound — file names are "
        + "the declared type's dotted Nest.Name path "
        + "(e.g. `Institute.Architecture.CLI.swift`); rename the file"
}

/// A file named exactly after a type it declares inherits that type's name: a compound in the
/// declared leaf is `compound type name`'s finding, not the path's. Segments naming an outer type
/// declared elsewhere are still checked here. The segment after `Swift.` names a standard library type, whose name is
/// the library's own, so it reads as one word.
internal func namingPathGrammarFindings(
    source: Source.File,
    severity: Diagnostic.Severity,
    tree: SourceFileSyntax,
    words: Swift::Set<Swift::String>,
    scope: NamingPathGrammarScope
) -> [Diagnostic.Record] {
    let path = source.filePath
    let parts = path.split(separator: "/", omittingEmptySubsequences: true).map(Swift::String.init)
    guard parts.count >= 2 else { return [] }
    guard let rootIndex = parts.firstIndex(where: { $0 == "Sources" || $0 == "Tests" })
    else { return [] }
    guard let filename = parts.last else { return [] }
    guard filename.hasSuffix(".swift") else { return [] }

    var records: [Diagnostic.Record] = []
    func emit(_ message: Swift::String) {
        guard !records.contains(where: { $0.message == message }) else { return }
        records.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.fileID,
                    filePath: source.filePath,
                    line: 1,
                    column: 1
                ),
                severity: severity,
                identifier: "path name grammar",
                message: message
            )
        )
    }

    let firstDirectory = parts.index(after: rootIndex)
    let fileIndex = parts.index(before: parts.endIndex)
    for segment in parts[firstDirectory..<fileIndex] {
        if namingPathGrammarSnapshotDirectoryIsInvalid(segment) {
            emit(namingPathGrammarSnapshotDirectoryMessage(segment: segment))
            continue
        }
        guard !namingPathGrammarDirectoryIsExempt(segment) else { continue }
        let compounds = namingPathGrammarCompoundWords(in: segment, words: words)
        if !compounds.isEmpty {
            emit(namingPathGrammarDirectoryMessage(segment: segment, words: compounds))
        }
    }

    guard scope == .directoriesAndFiles else { return records }
    var basename = Swift::String(filename.dropLast(".swift".count))
    if let plusIndex = basename.firstIndex(of: "+") {
        basename = Swift::String(basename[basename.startIndex..<plusIndex])
    }
    if let whereRange = basename.range(of: " where ") {
        basename = Swift::String(basename[basename.startIndex..<whereRange.lowerBound])
    }
    let collector = NamingPathGrammarPrimaryTypeCollector()
    collector.walk(tree)
    guard collector.declaresPrimaryType else { return records }
    for segment in namingPathGrammarCompoundSegments(basename: basename, paths: collector.paths, words: words) {
        emit(
            namingPathGrammarBasenameMessage(
                segment: segment,
                basename: Swift::String(filename.dropLast(".swift".count))
            )
        )
    }
    return records
}

internal final class NamingPathGrammarPrimaryTypeCollector: SyntaxVisitor {
    var declaresPrimaryType: Swift::Bool = false
    var paths: Swift::Set<Swift::String> = []

    init() { super.init(viewMode: .sourceAccurate) }

    private func name(of decl: DeclSyntax) -> Swift::String? {
        let token: TokenSyntax
        if let d = decl.as(StructDeclSyntax.self) {
            token = d.name
        } else if let d = decl.as(EnumDeclSyntax.self) {
            token = d.name
        } else if let d = decl.as(ClassDeclSyntax.self) {
            token = d.name
        } else if let d = decl.as(ActorDeclSyntax.self) {
            token = d.name
        } else if let d = decl.as(ProtocolDeclSyntax.self) {
            token = d.name
        } else {
            return nil
        }
        return token.text.filter { $0 != "`" }
    }

    private func isPrimary(_ decl: DeclSyntax) -> Swift::Bool {
        if let classDecl = decl.as(ClassDeclSyntax.self) {
            return !Naming.Visitor.extends(classDecl.inheritanceClause)
        }
        return decl.is(StructDeclSyntax.self)
            || decl.is(EnumDeclSyntax.self)
            || decl.is(ActorDeclSyntax.self)
            || decl.is(ProtocolDeclSyntax.self)
    }

    override func visit(_ node: SourceFileSyntax) -> SyntaxVisitorContinueKind {
        for item in Lint.Syntax.Conditional.statements(node.statements) {
            guard case .decl(let decl) = item.item else { continue }
            if let extensionDecl = decl.as(ExtensionDeclSyntax.self) {
                let base = extensionDecl.extendedType.trimmedDescription.filter { $0 != "`" }
                for member in extensionDecl.memberBlock.members where isPrimary(member.decl) {
                    declaresPrimaryType = true
                    if let name = name(of: member.decl) { paths.insert("\(base).\(name)") }
                }
                continue
            }
            if isPrimary(decl) {
                declaresPrimaryType = true
                if let name = name(of: decl) { paths.insert(name) }
            }
        }
        return .skipChildren
    }
}
