#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `test run trait` = Lint.Rule(
            .`test run trait`,
            default: .note,
            repair: { source in
                guard let test = Manifest.Test(source), !test.live else { return .unchanged }
                let rewriter = TestingTimeLimitRewriter()
                let rewritten = rewriter.visit(source.tree)
                guard rewriter.changed else { return .unchanged }
                return .edits([.rewrite(path: source.path, contents: rewritten.description)])
            }
        ) { source in
            guard let test = Manifest.Test(source), !test.live else { return [] }
            return `Testing Run Trait`.found(in: source.tree)
        }
    }
#endif
