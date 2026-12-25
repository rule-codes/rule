#if Command
    internal import Path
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
            let other = structureNamesakes(of: source.path, besides: source.path, in: source)
                .filter { $0.split(separator: "/").last.map { $0 != "\(name).swift" } ?? false }
                .min()
            let start = AbsolutePosition(utf8Offset: 0)
            if let other { return [Lint.Rule.Site(at: start, case: "clash", ["file": name, "other": other])] }
            guard name.contains("`") else { return [] }
            return [Lint.Rule.Site(at: start, case: "backticks", ["file": name, "bare": structureBareName(name)])]
        }
    }

    private func structureJudgedFileName(_ source: borrowing Lint.Source.Parsed) -> Swift::String? {
        let parts = source.path.portable.split(separator: "/")
        guard parts.dropLast().contains(where: { $0 == "Sources" || $0 == "Tests" }), let file = parts.last, file.hasSuffix(".swift")
        else { return nil }
        return Swift::String(file.dropLast(".swift".count))
    }

    internal func structureBareName(_ name: Swift::String) -> Swift::String {
        name.filter { $0 != "`" }
    }

    internal func structureNamesakes(
        of path: Path::Path,
        besides own: Path::Path,
        in source: borrowing Lint.Source.Parsed
    ) -> [Swift::String] {
        let others = source.index.imports.keys.filter { $0.portable != own.portable && structureHasOneFileName($0, path) }
        guard !others.isEmpty else { return [] }
        let targets = ManifestPackageSources.of(source)?.graph.targets.map { $0.directory + "/" } ?? []
        func target(_ file: Path::Path) -> Swift::String {
            let path = file.portable
            return targets.filter { path.hasPrefix($0) }.max { $0.count < $1.count }
                ?? path.split(separator: "/").prefix(2).joined(separator: "/")
        }
        let home = target(path)
        return others.filter { target($0) == home }.map(\.portable)
    }

    private func structureHasOneFileName(_ first: Path::Path, _ second: Path::Path) -> Swift::Bool {
        func letters(_ path: Path::Path) -> some Swift::Sequence<UInt8> {
            path.portable.utf8.reversed().lazy.prefix { $0 != UInt8(ascii: "/") }.filter { $0 != UInt8(ascii: "`") }
                .map { (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains($0) ? $0 | 0x20 : $0 }
        }
        return letters(first).elementsEqual(letters(second))
    }
#endif
