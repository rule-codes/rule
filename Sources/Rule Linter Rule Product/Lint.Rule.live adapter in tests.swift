#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `live adapter in tests` = Lint.Rule(
            .`live adapter in tests`,
            observe: { source, severity in
                let root = Lint.Rule.Scope.File.root(of: source)
                return Lint.Rule.observation(manifest: source, severity: severity, identifier: "live adapter in tests") { graph in
                    productLiveAdapterFindings(Product.Live(root: root, graph: graph))
                }
            }
        )
    }

    internal func productLiveAdapterFindings(_ live: Product.Live) -> [(position: AbsolutePosition, message: Swift::String)] {
        live.graph.targets.filter { $0.kind == .test }.compactMap { test in
            guard let path = live.path(from: test), let adapter = path.last, let reason = live.adapters[adapter] else { return nil }
            return (
                test.position,
                Guidance.Rule<Lint.Place>.`live adapter in tests`.message(
                    case: "reached adapter",
                    [
                        "target": test.name, "adapter": adapter, "reason": reason,
                        "path": path.map { "`\($0)`" }.joined(separator: " → "),
                    ]
                )
            )
        }
    }
#endif
