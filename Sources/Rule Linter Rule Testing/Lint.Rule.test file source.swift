#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `test file source` = Lint.Rule(.`test file source`, default: .note) { source in
            guard let test = Manifest.Test(source), let sources = test.sources else { return [] }
            let outline = `Testing Outline`(of: source.tree)
            guard !outline.isEmpty, let position = testingFileSuffixFirstDeclaration(in: source.tree) else { return [] }
            let named = sources.filter { $0.stem == test.subject }
            if named.isEmpty {
                return [Lint.Rule.Site(at: position, case: "no source", ["file": test.subject ?? test.stem])]
            }
            if test.front || named.contains(where: { $0.folders == test.folders }) { return [] }
            let folder = named[0].folders.joined(separator: "/")
            let place = folder.isEmpty ? "the target's own folder" : "the folder `\(folder)`"
            return [Lint.Rule.Site(at: position, case: "other folder", ["file": named[0].stem, "place": place, "base": "\(test.base)"])]
        }
    }
#endif
