public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// While rule-codes/toolchain-issues#1 is open, no `.product(...)` target dependency carries
    /// `condition: .when(traits: [...])`: SwiftPM cannot resolve a package the graph reaches with two trait sets when a
    /// trait gates a dependency. A trait still gates its target's source with `#if`. Removed, and the conditions may
    /// come back, when rule-codes/toolchain-issues#1 is fixed.
    public static let `trait conditional product dependency` = Lint.Rule(
        id: "trait conditional product dependency",
        default: .warning,
        controls: [
            .init(
                id: "trait conditional product dependency conditioned",
                source: "let package = Package(name: \"swift-owner\", traits: [.trait(name: \"Glob\")], targets: ["
                    + ".target(name: \"Owner Glob\", dependencies: [.product(name: \"Glob\", package: \"swift-glob\", "
                    + "condition: .when(traits: [\"Glob\"]))])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "trait conditional product dependency unconditional and platform conditions",
                source: "let package = Package(name: \"swift-owner\", traits: [.trait(name: \"Glob\")], targets: ["
                    + ".target(name: \"Owner Glob\", dependencies: [.product(name: \"Glob\", package: \"swift-glob\"), "
                    + ".product(name: \"Darwin\", package: \"swift-darwin\", condition: .when(platforms: [.macOS]))])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "trait conditional product dependency outside manifest",
                source: "let dependency = Target.Dependency.product(name: \"Glob\", package: \"swift-glob\", "
                    + "condition: .when(traits: [\"Glob\"]))",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Rule.manifestGraphObservation(
                source,
                severity: severity,
                identifier: "trait conditional product dependency"
            ) { graph in
                graph.targets.flatMap { target in
                    target.edges.filter { edge in
                        guard case .product = edge.reference else { return false }
                        return edge.gated
                    }.map { edge in
                        (
                            edge.position,
                            "[trait conditional product dependency]: while rule-codes/toolchain-issues#1 is open, no "
                                + "product dependency carries a trait condition. `\(target.name)` takes it under "
                                + edge.traits.map { "`\($0)`" }.joined(separator: ", ") + "; drop the condition and "
                                + "gate the target's source with `#if` that trait instead. SwiftPM cannot resolve a "
                                + "package that the graph reaches with two trait sets when a trait gates a dependency."
                        )
                    }
                }
            }
        }
    )
}
