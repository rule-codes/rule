public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// A `.package(...)` dependency that no target uses: no target's `.product(..., package:)` and no plugin names it.
    /// SwiftPM still reads it in every consumer's graph, and when it asks for a trait that gates a dependency a
    /// consumer can stop resolving (rule-codes/toolchain-issues#51). A nested package (a leaf), which nothing depends
    /// on, may declare a package only to unify its traits (rule-codes/toolchain-issues#1), and is not judged.
    public static let `unused package dependency` = Lint.Rule(
        id: "unused package dependency",
        default: .warning,
        controls: [
            .init(
                id: "unused package dependency asking for a trait",
                source: "let package = Package(name: \"performer\", dependencies: ["
                    + ".package(url: \"https://github.com/rule-codes/geometry\", branch: \"main\", traits: [\"Affine\"]), "
                    + ".package(url: \"https://github.com/rule-codes/motion\", branch: \"main\")], targets: ["
                    + ".target(name: \"Performer\", dependencies: [.product(name: \"Motion\", package: \"motion\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unused package dependency used by a test target",
                source: "let package = Package(name: \"performer\", dependencies: ["
                    + ".package(url: \"https://github.com/rule-codes/sqlite.git\", branch: \"main\")], targets: ["
                    + ".target(name: \"Performer\"), .testTarget(name: \"Performer Tests\", dependencies: ["
                    + "\"Performer\", .product(name: \"SQLite\", package: \"sqlite\")])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "unused package dependency in a nested package",
                source: "let package = Package(name: \"owner-app\", dependencies: ["
                    + ".package(name: \"owner\", path: \"..\"), "
                    + ".package(url: \"https://github.com/rule-codes/geometry\", branch: \"main\", traits: [\"Affine\"])], "
                    + "targets: [.target(name: \"Owner App\", dependencies: [.product(name: \"Owner\", package: \"owner\")])])",
                path: "owner-app/Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "unused package dependency outside manifest",
                source: "let dependency = Package.Dependency.package(url: \"https://github.com/rule-codes/geometry\", branch: \"main\")",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            let nested = !manifestIsRootManifest(source)
            return Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "unused package dependency") {
                nested ? nil : manifestUnusedPackageDependencyFindings($0)
            }
        }
    )
}

internal func manifestUnusedPackageDependencyFindings(
    _ graph: ManifestGraph
) -> [(position: AbsolutePosition, message: Swift::String)] {
    var used = graph.pluginPackages
    for target in graph.targets {
        for edge in target.edges {
            if case .product(_, let package) = edge.reference { used.insert(package.lowercased()) }
        }
    }
    return graph.dependencies.filter { dependency in
        !used.contains(dependency.identity) && !(dependency.name.map(used.contains) ?? false)
    }.map { dependency in
        (
            dependency.position,
            "[unused package dependency]: a package dependency that no target uses is removed. No target or plugin "
                + "of this package names `\(dependency.identity)`, yet SwiftPM reads it in every consumer's graph"
                + (dependency.traits
                    ? ", and the traits it asks for can stop a consumer from resolving (rule-codes/toolchain-issues#51)."
                    : ".")
                + " Remove the declaration."
        )
    }
}
