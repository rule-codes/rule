#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `bare file name` = Lint.Rule(
            .`bare file name`,
            default: .error,
            repair: { source in
                guard let name = structureJudgedFileName(source), name.contains("`") else { return .unchanged }
                return structureRename(source, to: structureBareName(name))
            }
        ) { source in
            guard let name = structureJudgedFileName(source) else { return [] }
            let other = structureNamesakes(of: source.path.underlying, besides: source.path.underlying, in: source)
                .filter { $0.split(separator: "/").last.map { $0 != "\(name).swift" } ?? false }
                .min()
            let start = AbsolutePosition(utf8Offset: 0)
            if let other { return [Lint.Rule.Site(at: start, case: "clash", ["file": name, "other": other])] }
            guard name.contains("`") else { return [] }
            return [Lint.Rule.Site(at: start, case: "backticks", ["file": name, "bare": structureBareName(name)])]
        }
    }

    private func structureJudgedFileName(_ source: borrowing Lint.Source.Parsed) -> Swift::String? {
        let parts = source.path.underlying.split(separator: "/")
        guard parts.dropLast().contains(where: { $0 == "Sources" || $0 == "Tests" }), let file = parts.last, file.hasSuffix(".swift")
        else { return nil }
        return Swift::String(file.dropLast(".swift".count))
    }

    internal func structureBareName(_ name: Swift::String) -> Swift::String {
        name.filter { $0 != "`" }
    }

    internal func structureNamesakes(
        of path: Swift::String,
        besides own: Swift::String,
        in source: borrowing Lint.Source.Parsed
    ) -> [Swift::String] {
        let others = source.index.imports.keys.map(\.underlying).filter { $0 != own && structureHasOneFileName($0, path) }
        guard !others.isEmpty else { return [] }
        let targets = ManifestPackageSources.of(source)?.graph.targets.map { $0.directory + "/" } ?? []
        func target(_ path: Swift::String) -> Swift::String {
            targets.filter { path.hasPrefix($0) }.max { $0.count < $1.count }
                ?? path.split(separator: "/").prefix(2).joined(separator: "/")
        }
        let home = target(path)
        return others.filter { target($0) == home }
    }

    private func structureHasOneFileName(_ first: Swift::String, _ second: Swift::String) -> Swift::Bool {
        func letters(_ path: Swift::String) -> some Sequence<UInt8> {
            path.utf8.reversed().lazy.prefix { $0 != UInt8(ascii: "/") }.filter { $0 != UInt8(ascii: "`") }
                .map { (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains($0) ? $0 | 0x20 : $0 }
        }
        return letters(first).elementsEqual(letters(second))
    }
#endif
