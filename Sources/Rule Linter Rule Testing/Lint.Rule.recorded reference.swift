#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `recorded reference` = Lint.Rule(.`recorded reference`, default: .note) { source in
            guard Manifest.Test(source) != nil else { return [] }
            return `Testing Recorded Reference`.found(in: source.tree).map { Lint.Rule.Site(at: $0) }
        }
    }
#endif
