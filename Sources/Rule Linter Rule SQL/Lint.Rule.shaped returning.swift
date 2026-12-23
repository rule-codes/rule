#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `shaped returning` = Lint.Rule(.`shaped returning`) { source in
            ReducedFetchVisitor(returning: true, in: source.tree).reducers.map { Site($0) }
        }
    }
#endif
