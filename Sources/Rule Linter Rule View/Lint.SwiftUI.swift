#if Command
    internal import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Lint {

        public enum SwiftUI {}
    }

    extension Lint.SwiftUI {

        static func sites(_ kind: Kind, in source: borrowing Lint.Source.Parsed, case name: Swift::String? = nil) -> [Lint.Rule.Site] {
            hits(kind, in: source).map { hit in
                guard let name else { return Lint.Rule.Site(hit.node, here: "Here: \(hit.detail).") }
                return Lint.Rule.Site(hit.node, case: name, ["detail": hit.detail])
            }
        }

        static func hits(_ kind: Kind, in source: borrowing Lint.Source.Parsed) -> [Hit] {
            Visitor.hits(in: source.tree, index: Lint.Rule.Scope.Index.of(source)).filter { $0.kind == kind }
        }
    }
#endif
