public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `path name grammar` = Lint.Rule.`path name grammar`(words: [])

    public static func `path name grammar`(words: Swift::Set<Swift::String>) -> Lint.Rule {
        namingPathGrammarRule(words: words, scope: .directoriesAndFiles)
    }

    public static let `path name grammar of directories` = namingPathGrammarRule(words: [], scope: .directories)
}

private enum NamingPathGrammarScope {
    case directoriesAndFiles
    case directories
}

private func namingPathGrammarRule(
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
                path: "Sources/RuleArchitectureCLI/Command.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "path name grammar spaced directory",
                source: "struct Command {}",
                path: "Sources/Rule Architecture CLI/Command.swift",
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
            .init(
                id: "path name grammar test file named for its source file",
                source: "@Suite struct `Clip.BlockQuote.Element Tests` {}",
                path: "Tests/Fixture Tests/Clip.BlockQuote.Element Tests.swift",
                expectation: .clean,
                files: ["Sources/Fixture/Clip.BlockQuote.Element.swift": "extension Clip.BlockQuote {}"]
            ),
            .init(
                id: "path name grammar test file named for no source file",
                source: "@Suite struct `Clip.BlockQuote.Element Tests` {}",
                path: "Tests/Fixture Tests/Clip.BlockQuote.Element Tests.swift",
                expectation: scope == .directories ? .clean : .findings(1),
                files: ["Sources/Fixture/Clip.swift": "public enum Clip {}"]
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            namingPathGrammarFindings(
                source: source.file,
                severity: severity,
                tree: source.tree,
                files: source.index.imports.keys.map(\.underlying),
                words: words,
                scope: scope
            )
        },
        repair: { source in namingPathGrammarRepair(source, words: words, scope: scope) }
    )
}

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

private func namingPathGrammarRepair(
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
    let collector = NamingPathGrammarPrimaryTypeCollector(in: source.tree)
    guard collector.declaresPrimaryType, collector.paths.count == 1, let declared = collector.paths.first,
        declared != basename, !declared.contains("/"), !declared.contains(where: \.isWhitespace),
        !namingPathGrammarCompoundSegments(basename: basename, paths: collector.paths, words: words).isEmpty,
        namingPathGrammarCompoundSegments(basename: declared, paths: collector.paths, words: words).isEmpty
    else { return .unchanged }

    let directory = path.lastIndex(of: "/").map { Swift::String(path[...$0]) } ?? ""
    let target = directory + declared + suffix + ".swift"
    let folded = target.lowercased()
    let module = folded.split(separator: "/")
    for other in source.index.imports.keys.map(\.underlying) where other != path {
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
        + "(e.g. `Rule Architecture CLI`); rename the directory"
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
        + "(e.g. `Rule.Architecture.CLI.swift`); rename the file"
}

private func namingPathGrammarNamesSourceFile(
    test stem: Swift::String,
    among files: [Swift::String]
) -> Swift::Bool {
    guard stem.hasSuffix(" Tests") else { return false }
    let name = stem.dropLast(" Tests".count).filter { $0 != "`" } + ".swift"
    return files.contains { file in
        let parts = file.split(separator: "/")
        return parts.contains("Sources") && parts.last.map { $0.filter { $0 != "`" } } == name
    }
}

private func namingPathGrammarFindings(
    source: Source.File,
    severity: Diagnostic.Severity,
    tree: SourceFileSyntax,
    files: [Swift::String],
    words: Swift::Set<Swift::String>,
    scope: NamingPathGrammarScope
) -> [Diagnostic.Record] {
    let path = source.name.path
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
                    fileID: source.name.id,
                    filePath: source.name.path,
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
    if parts[rootIndex] == "Tests", namingPathGrammarNamesSourceFile(test: basename, among: files) { return records }
    if let plusIndex = basename.firstIndex(of: "+") {
        basename = Swift::String(basename[basename.startIndex..<plusIndex])
    }
    if let whereRange = basename.range(of: " where ") {
        basename = Swift::String(basename[basename.startIndex..<whereRange.lowerBound])
    }
    let collector = NamingPathGrammarPrimaryTypeCollector(in: tree)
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
