internal import Institute_Linter_Rule_Manifest
public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// R1, R9, Q7: in a package something else depends on (a root), no target but a test target links a heavy package:
    /// a database driver, NIO or an HTTP server, http-server's Hummingbird bridge, a UI architecture library, or a
    /// system C library. A leaf, a package nested in the product's repository, is where they go. That an instance root
    /// links no `… Test Support` outside its tests is `test support dependency`.
    public static let `heavy dependency` = Lint.Rule(
        id: "heavy dependency",
        default: .warning,
        controls: [
            .init(
                id: "heavy dependency driver in a root target",
                source: "let package = Package(name: \"census\", targets: ["
                    + ".target(name: \"Census Store\", dependencies: [.product(name: \"SQLite\", package: \"sqlite\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "heavy dependency driver in a root test target",
                source: "let package = Package(name: \"census\", targets: ["
                    + ".target(name: \"Census Store\", dependencies: [.product(name: \"SQL\", package: \"sql\")]), "
                    + ".testTarget(name: \"Census Store Tests\", dependencies: [\"Census Store\", "
                    + ".product(name: \"SQLite\", package: \"sqlite\")])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "heavy dependency hummingbird bridge",
                source: "let package = Package(name: \"census\", targets: ["
                    + ".target(name: \"Census Site\", dependencies: [.product(name: \"HTTP Server Hummingbird\", "
                    + "package: \"http-server\"), .product(name: \"HTTP Server\", package: \"http-server\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "heavy dependency in a leaf",
                source: "let package = Package(name: \"census-server\", dependencies: [.package(name: \"census\", "
                    + "path: \"..\")], targets: [.target(name: \"Census Server\", dependencies: ["
                    + ".product(name: \"HTTP Server Hummingbird\", package: \"http-server\")])])",
                path: "census-server/Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            let nested = !manifestIsRootManifest(source)
            return Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "heavy dependency") { graph in
                nested ? nil : productHeavyDependencyFindings(graph)
            }
        }
    )
}

internal func productHeavyDependencyFindings(
    _ graph: ManifestGraph
) -> [(position: AbsolutePosition, message: Swift::String)] {
    let statement =
        "[heavy dependency] [R1]: in a package something else depends on, no target but a test target links a heavy "
        + "package (a database driver, NIO or an HTTP server, a UI architecture library, a system C library)."
    let reason =
        " SwiftPM resolves the dependencies of every product of a dependency, used or not, so it reaches every "
        + "consumer's `Package.resolved`; a test-only dependency reaches none. Move the code that names it into a leaf."
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []
    for target in graph.targets where target.kind != .test {
        if target.c, target.kind == .other {
            findings.append((target.position, statement + " `\(target.name)` is a system library." + reason))
        }
        for edge in target.edges {
            guard case .product(let name, let package) = edge.reference, productIsHeavy(name, of: package) else {
                continue
            }
            findings.append(
                (edge.position, statement + " `\(target.name)` links `\(name)` of `\(package)`." + reason)
            )
        }
    }
    return findings
}
