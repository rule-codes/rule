#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax
    internal import Package

    extension Lint.Rule {
        public static let `exported target` = Lint.Rule(.`exported target`) { source in
            guard let sources = ManifestPackageSources.of(source),
                let owner = sources.target(containing: Path::Path(checking: ManifestPackageSources.relative(source))),
                owner.kind == .regular
            else { return nil }
            guard owner.name == sources.graph.primaryTarget?.name else { return [] }
            var targets: [Swift::String: Swift::String] = [:]
            for target in sources.graph.targets where target.kind != .test && target.name != owner.name {
                targets[Package::Package.Module(of: target.name).name] = target.name
            }
            return Lint.Syntax.collect(ImportDeclSyntax.self, in: source.tree).compactMap { node -> Lint.Rule.Site? in
                guard
                    let attribute = node.attributes.lazy.compactMap({ $0.as(AttributeSyntax.self) })
                        .first(where: { $0.attributeName.trimmedDescription == "_exported" }),
                    let module = node.path.first?.name.identifier?.name,
                    let target = targets[module]
                else { return nil }
                return Lint.Rule.Site(
                    attribute,
                    case: "re-export",
                    ["owner": owner.name, "target": target]
                )
            }
        }
    }
#endif
