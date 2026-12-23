#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    public import Rule
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `c library selection` = Lint.Rule.`c library selection`(in: .init())

        public static func `c library selection`(in standing: Rule::Rule.Repository.Standing) -> Lint.Rule {
            let platform = standing.layer != nil
            return Lint.Rule(
                .`c library selection`(platform: platform),
                repair: { source in
                    guard platform, !`Platform C Library Selection`.found(in: source.tree).isEmpty else { return .unchanged }
                    guard let library = `Platform C Library Selection`.library(of: source) else {
                        return .refused(.other(code: "c-library-dependency", detail: "the target depends on no `… C Library`"))
                    }
                    guard let contents = `Platform C Library Selection`.repaired(source.tree, library: library) else {
                        return .refused(.other(code: "c-library-import", detail: "the file does not import `\(library)`"))
                    }
                    return .edits([.rewrite(path: source.path, contents: contents)])
                }
            ) { source in
                guard platform else { return nil }
                return `Platform C Library Selection`.found(in: source.tree).map { found in
                    Lint.Rule.Site(found.node, case: "branches of one module")
                }
            }
        }
    }
#endif
