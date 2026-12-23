#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `module selector spelling` = Lint.Rule(
            .`module selector spelling`,
            repair: { source in
                let names = NamingModuleSelectorImports.names(in: source.tree)
                let visitor = NamingModuleSelectorSpellingVisitor(
                    modules: NamingModuleSelectorImports.modules(among: names, types: source.types, index: source.index),
                    shown: NamingModuleSelectorImports.shown(names, in: source.tree.description),
                    tree: source.tree
                )
                let periods = zip(visitor.periods, visitor.periodModules).filter { visitor.shown.contains($0.1) }
                guard !periods.isEmpty else { return .unchanged }
                let text = source.tree.description
                var bytes = Swift::Array(text.utf8)
                for (offset, module) in periods.sorted(by: { $0.0 > $1.0 }) {
                    bytes.replaceSubrange(offset..<offset + 1, with: "::\(module).".utf8)
                }
                return .edits([
                    .rewrite(path: source.path, contents: Swift::String(decoding: bytes, as: Swift::UTF8.self))
                ])
            }
        ) { source in
            let names = NamingModuleSelectorImports.names(in: source.tree)
            let visitor = NamingModuleSelectorSpellingVisitor(
                modules: NamingModuleSelectorImports.modules(among: names, types: source.types, index: source.index),
                shown: NamingModuleSelectorImports.shown(names, in: source.tree.description),
                tree: source.tree
            )
            return visitor.matches
        }
    }
#endif
