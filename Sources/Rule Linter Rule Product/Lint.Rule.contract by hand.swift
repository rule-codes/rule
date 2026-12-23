#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `contract by hand` = Lint.Rule(.`contract by hand`) { source in
            Lint.Rule.productSites(source) { place in
                guard !place.test else { return nil }
                var sites: [Lint.Rule.Site] = []
                if place.role != "Routing" {
                    sites += ContractByHandVisitor.routers(in: source.tree, requirements: source.index.requirements)
                        .map { found in
                            Lint.Rule.Site(at: found.position, case: "routable by hand", ["contract": found.contract])
                        }
                }
                if place.role == "Remote" {
                    sites += ContractByHandVisitor.closures(in: source.tree, root: Lint.Rule.Scope.File.root(of: source))
                        .map { found in
                            Lint.Rule.Site(
                                at: found.position,
                                case: "client by closures",
                                ["contract": found.contract, "target": place.target]
                            )
                        }
                }
                return sites
            }
        }
    }
#endif
