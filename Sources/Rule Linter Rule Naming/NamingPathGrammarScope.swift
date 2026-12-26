#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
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
        let definition = Guidance.Rule<Lint.Place>.`path name grammar`(files: scope == .directoriesAndFiles)
        return Lint.Rule(
            definition,
            repair: { source in namingPathGrammarRepair(source, words: words, scope: scope) }
        ) { source in
            namingPathGrammarSites(
                path: source.address,
                tree: source.tree,
                files: source.index.imports.keys.map(\.portable),
                words: words,
                scope: scope
            )
        }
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
        let path = source.path.portable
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
        for other in source.index.imports.keys.map(\.portable) where other != path {
            let candidate = other.lowercased()
            if candidate == folded { return .unchanged }
            let components = candidate.split(separator: "/")
            if components.prefix(2).elementsEqual(module.prefix(2)), components.last == module.last { return .unchanged }
        }
        guard let moved = try? Path::Path(validating: target) else { return .unchanged }
        return .edits([.move(from: source.path, to: moved)])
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

    private func namingPathGrammarNamesSourceFile(
        test stem: Swift::String,
        among files: [Swift::String]
    ) -> Swift::Bool {
        guard stem.hasSuffix(" Tests") else { return false }
        let name = stem.dropLast(" Tests".count) + ".swift"
        return files.contains { file in
            let parts = file.split(separator: "/")
            return parts.contains("Sources") && parts.last.map { $0 == name } == true
        }
    }

    private func namingPathGrammarSites(
        path: Path::Path,
        tree: SourceFileSyntax,
        files: [Swift::String],
        words: Swift::Set<Swift::String>,
        scope: NamingPathGrammarScope
    ) -> [Lint.Rule.Site] {
        let parts = path.portable.split(separator: "/", omittingEmptySubsequences: true).map(Swift::String.init)
        guard parts.count >= 2 else { return [] }
        guard let rootIndex = parts.firstIndex(where: { $0 == "Sources" || $0 == "Tests" })
        else { return [] }
        guard let filename = parts.last else { return [] }
        guard filename.hasSuffix(".swift") else { return [] }

        var sites: [Lint.Rule.Site] = []
        func emit(_ name: Swift::String, _ values: [Swift::String: Swift::String]) {
            let site = Lint.Rule.Site(at: AbsolutePosition(utf8Offset: 0), case: name, values)
            guard !sites.contains(site) else { return }
            sites.append(site)
        }

        let firstDirectory = parts.index(after: rootIndex)
        let fileIndex = parts.index(before: parts.endIndex)
        for segment in parts[firstDirectory..<fileIndex] {
            if namingPathGrammarSnapshotDirectoryIsInvalid(segment) {
                emit("snapshot directory", ["segment": segment])
                continue
            }
            guard !namingPathGrammarDirectoryIsExempt(segment) else { continue }
            let compounds = namingPathGrammarCompoundWords(in: segment, words: words)
            if !compounds.isEmpty {
                emit(
                    "directory",
                    [
                        "segment": segment,
                        "noun": "word\(compounds.count == 1 ? "" : "s")",
                        "words": compounds.map { "'\($0)'" }.joined(separator: ", "),
                    ]
                )
            }
        }

        guard scope == .directoriesAndFiles else { return sites }
        var basename = Swift::String(filename.dropLast(".swift".count))
        if parts[rootIndex] == "Tests", namingPathGrammarNamesSourceFile(test: basename, among: files) { return sites }
        if let plusIndex = basename.firstIndex(of: "+") {
            basename = Swift::String(basename[basename.startIndex..<plusIndex])
        }
        if let whereRange = basename.range(of: " where ") {
            basename = Swift::String(basename[basename.startIndex..<whereRange.lowerBound])
        }
        let collector = NamingPathGrammarPrimaryTypeCollector(in: tree)
        guard collector.declaresPrimaryType else { return sites }
        for segment in namingPathGrammarCompoundSegments(basename: basename, paths: collector.paths, words: words) {
            emit("file name", ["segment": segment, "basename": Swift::String(filename.dropLast(".swift".count))])
        }
        return sites
    }
#endif
