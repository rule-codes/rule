#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `exported target` = Lint.Rule(.`exported target`) { source in
            guard let sources = ManifestPackageSources.of(source),
                let owner = sources.target(containing: ManifestPackageSources.relative(source)),
                owner.kind == .regular
            else { return nil }
            guard owner.name == sources.graph.primaryTarget?.name else { return [] }
            var targets: [Swift::String: Swift::String] = [:]
            for target in sources.graph.targets where target.kind != .test && target.name != owner.name {
                targets[architectureExportedTargetModule(target.name)] = target.name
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

    internal func architectureExportedTargetModule(_ target: Swift::String) -> Swift::String {
        Swift::String(target.map { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") ? $0 : "_" })
    }
#endif
