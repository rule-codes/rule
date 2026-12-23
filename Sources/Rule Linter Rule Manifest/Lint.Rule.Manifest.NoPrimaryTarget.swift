#if Command
    internal import Lint
    internal import Lint_Place
    internal import Package
    internal import Rule_Definitions
    internal import SwiftSyntax

    internal func manifestNoPrimaryTargetMessage(_ graph: Manifest.Graph, package: Swift::String) -> Swift::String? {
        let definition = Guidance.Rule<Lint.Place>.`no primary target`
        guard let primary = graph.primaryTarget else {
            let concept = graph.concept
            if packageTargetImportEdgeToolchainModules.contains(where: { Package.Concept(type: [$0]) == concept }) {
                return nil
            }
            let products = graph.products.map { "`\($0.name)`" }.joined(separator: ", ")
            return definition.message(case: "no target", ["package": package, "products": products])
        }
        if let product = graph.primaryProduct, product.targets.contains(primary.name) { return nil }
        if let product = graph.primaryProduct {
            return definition.message(here: "The product `\(product.name)` does not hold the target `\(primary.name)`.")
        }
        return definition.message(
            here: "No library product exposes `\(primary.name)`; add `.library(name: \"\(primary.name)\", "
                + "targets: [\"\(primary.name)\"])`."
        )
    }
#endif
