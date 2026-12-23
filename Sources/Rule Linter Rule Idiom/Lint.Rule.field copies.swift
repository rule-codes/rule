#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `field copies` = Lint.Rule(.`field copies`, default: .note) { source in
            Idiom.Copy.rows(in: source.tree).map(\.site)
        }
    }
#endif
