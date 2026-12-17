internal import Package
internal import Package_Graph_Syntax
internal import SwiftSyntax

internal func manifestTargetSourceGate(
    _ target: Swift::String,
    in sources: ManifestPackageSources?,
    declared: Swift::Set<Swift::String>
) -> Swift::Set<Swift::String> {
    guard let sources, let files = sources.files[target] else { return [] }
    return Package.Trait.Gate.traits(of: files.map { sources.facts[$0]?.gate ?? .open }, declared: declared)
}

internal func manifestTraitConditionalProductDependencyFindings(
    _ graph: Manifest.Graph,
    gate: (Swift::String) -> Swift::Set<Swift::String>
) -> [(position: AbsolutePosition, message: Swift::String)] {
    let implied = Swift::Set(graph.enabled.values.joined())
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []
    for target in graph.targets where target.kind == .regular || target.kind == .macro {
        let products = target.edges.filter { edge in
            guard case .product = edge.reference else { return false }
            return true
        }
        guard !products.isEmpty else { continue }
        let sourceGate = gate(target.name)
        for edge in products {
            if edge.gated {
                let reached = edge.traits.filter(implied.contains)
                guard !reached.isEmpty else { continue }
                findings.append(
                    (
                        edge.position,
                        "[trait conditional product dependency]: while rule-codes/toolchain-issues#49 is open, no "
                            + "product dependency carries a condition on a trait that another trait implies. `"
                            + target.name + "` takes it under " + reached.map { "`\($0)`" }.joined(separator: ", ")
                            + ", which another trait of this package switches on; drop the condition and gate the "
                            + "target's source with `#if` that trait instead. SwiftPM fails to resolve a graph where "
                            + "only an implied trait switches on a trait condition."
                    )
                )
            } else if !sourceGate.isEmpty, sourceGate.isDisjoint(with: implied) {
                let traits = sourceGate.sorted()
                findings.append(
                    (
                        edge.position,
                        "[trait conditional product dependency]: a product dependency that only one trait's code "
                            + "uses carries that trait as its condition. The source of `\(target.name)` is wholly "
                            + "behind " + traits.map { "`\($0)`" }.joined(separator: " or ") + ", yet it takes this "
                            + "product without a condition; add `condition: .when(traits: ["
                            + traits.map { "\"\($0)\"" }.joined(separator: ", ") + "])`. Without it, every consumer "
                            + "resolves and loads the dependency, also with the trait switched off."
                    )
                )
            }
        }
    }
    return findings
}
