#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `partial rendering` = Lint.Rule(.`partial rendering`, default: .note) { source in
            guard Manifest.Test(source) != nil else { return [] }
            return `Testing Partial Rendering`.found(in: source.tree).map { position, name in
                Lint.Rule.Site(at: position, case: "piece", ["name": name])
            }
        }
    }
#endif
