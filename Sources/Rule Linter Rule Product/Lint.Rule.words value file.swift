#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `words value file` = Lint.Rule(.`words value file`) { source in
            Lint.Rule.productSites(source) { place in
                guard !place.test else { return nil }
                return WordsValueVisitor.crowded(in: source.tree).map { value in
                    Lint.Rule.Site(at: value.position, case: "shared file", ["words": value.words, "name": value.name])
                }
            }
        }
    }
#endif
