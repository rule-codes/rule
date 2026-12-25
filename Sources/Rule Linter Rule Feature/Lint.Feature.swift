#if Command
    internal import Path
    package import Lint
    package import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Lint {

        package enum Feature {}
    }

    extension Lint.Feature {

        package static let suffix: Swift::String = " Feature"

        package static func sites(
            _ kind: Kind,
            in source: borrowing Lint.Source.Parsed,
            case name: Swift::String,
            reach: Reach = .feature
        ) -> [Lint.Rule.Site] {
            hits(kind, in: source, reach: reach).map { hit in
                Lint.Rule.Site(hit.node, case: name, ["detail": hit.detail])
            }
        }

        static func hits(_ kind: Kind, in source: borrowing Lint.Source.Parsed, reach: Reach) -> [Hit] {
            let everywhere = reach == .app && !Self.isTest(source.path)
            let scan = Scan(
                tree: source.tree,
                index: Lint.Rule.Scope.Index.of(source),
                target: everywhere || (reach == .feature && Lint.Scope.Target.named(source.path, suffix: suffix)),
                computed: kind == .changeOfComputed ? Lint.Feature.Computed.names(source) : []
            )
            return scan.hits.filter { $0.kind == kind }
        }

        static func isTest(_ file: Path::Path) -> Swift::Bool {
            let path = file.portable
            return path.hasPrefix("Tests/") || path.contains("/Tests/")
        }
    }
#endif
