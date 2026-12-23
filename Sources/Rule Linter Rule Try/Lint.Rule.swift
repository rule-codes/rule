#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `unchecked try outside tests` = Lint.Rule(.`unchecked try outside tests`) { source in
            let path = source.file.name.id
            guard path.hasPrefix("Sources/") || path.contains("/Sources/") else {
                return []
            }
            return Lint.Syntax.collect(
                TryExprSyntax.self,
                in: source.tree,
                where: { $0.questionOrExclamationMark?.tokenKind == .exclamationMark }
            ).map { Lint.Rule.Site($0) }
        }
    }
#endif
