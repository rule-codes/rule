#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `variable named impl` = Lint.Rule(.`variable named impl`) { source in
            namingImplSites(in: source.tree)
        }
    }

    internal func namingImplSites(in tree: SourceFileSyntax) -> [Lint.Rule.Site] {
        Lint.Syntax.collect(VariableDeclSyntax.self, in: tree).flatMap { node in
            node.bindings.compactMap { binding in
                guard let pattern = binding.pattern.as(IdentifierPatternSyntax.self),
                    pattern.identifier.text == "impl" || pattern.identifier.text == "_impl"
                else { return nil }
                return Lint.Rule.Site(pattern.identifier)
            }
        }
    }
#endif
