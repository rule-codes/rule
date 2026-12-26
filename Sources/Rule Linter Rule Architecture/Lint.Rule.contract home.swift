#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `contract home` = Lint.Rule(.`contract home`) { source in
            guard let sources = ManifestPackageSources.of(source),
                let owner = sources.target(containing: Path::Path(checking: ManifestPackageSources.relative(source))),
                owner.kind == .regular
            else { return nil }
            let places = `Contract Home`.Places(graph: sources.graph, target: owner)
            guard !places.contracts.isEmpty, !places.vendors.isEmpty else { return [] }
            return Lint.Syntax.collect(ExtensionDeclSyntax.self, in: source.tree).flatMap { node in
                places.answers(in: node).map { answer in
                    Lint.Rule.Site(
                        at: answer.position,
                        case: "misplaced answer",
                        [
                            "type": answer.type,
                            "contract": answer.contract,
                            "vendor": answer.vendor,
                            "home": "\(Rule.interfaces)/\(answer.vendor)",
                            "owner": owner.name,
                        ]
                    )
                }
            }
        }
    }
#endif
