internal import Institute_Linter_Rule_Manifest
public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// R1, R9, Q7: in a package something else depends on (a root), no target but a test target links a heavy package:
    /// a database driver, NIO or an HTTP server, http-server's Hummingbird bridge, a UI architecture library, or a
    /// system C library. A leaf, a package nested in the product's repository, is where they go. Nor does a root ship
    /// Test Support: no target but a test target or a Test Support target links a `… Test Support` (R13, X7), so an
    /// instance root ships no invented data. Nor does a root ask a dependency that a shipped target links for a heavy
    /// trait (`http-client` with `AsyncHTTPClient`): the trait reaches every consumer as the package does. A root that
    /// nothing depends on (an instance that is itself a leaf) disables the rule in its lint configuration.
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
                id: "heavy dependency test support in a shipped root target",
                source: "let package = Package(name: \"nl.census\", targets: ["
                    + ".target(name: \"NL Census\", dependencies: [.product(name: \"Census Test Support\", "
                    + "package: \"census\")]), .target(name: \"NL Census Test Support\", dependencies: [\"NL Census\", "
                    + ".product(name: \"Census Test Support\", package: \"census\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "heavy dependency heavy trait of a light package",
                source: "let package = Package(name: \"census\", dependencies: [.package(url: "
                    + "\"https://github.com/rule-codes/http-client\", branch: \"main\", traits: [\"AsyncHTTPClient\"])], "
                    + "targets: [.target(name: \"Census Remote\", dependencies: [.product(name: \"HTTP Client\", "
                    + "package: \"http-client\")])])",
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
            .init(
                id: "heavy dependency in a leaf linted on its own",
                source: "let package = Package(name: \"census-server\", dependencies: [.package(name: \"census\", "
                    + "path: \"..\")], targets: [.target(name: \"Census Server\", dependencies: ["
                    + ".product(name: \"PostgreSQL\", package: \"postgresql\")])])",
                path: "Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            let nested = !manifestIsRootManifest(source)
            let traits = ProductHeavyTraitVisitor(viewMode: .sourceAccurate)
            traits.walk(source.tree)
            return Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "heavy dependency") { graph in
                guard !productManifestIsLeaf(nested: nested, graph) else { return nil }
                return productHeavyDependencyFindings(graph) + productHeavyTraitFindings(traits, graph)
            }
        }
    )
}

internal func productHeavyTraitFindings(
    _ traits: ProductHeavyTraitVisitor,
    _ graph: ManifestGraph
) -> [(position: AbsolutePosition, message: Swift::String)] {
    let shipped = Swift::Set(
        graph.targets.filter { $0.kind != .test }.flatMap { target in
            target.edges.compactMap { edge -> Swift::String? in
                guard case .product(_, let package) = edge.reference else { return nil }
                return package.lowercased()
            }
        }
    )
    return traits.found.filter { shipped.contains($0.package) }.map { found in
        (
            found.position,
            "[heavy dependency] [R1]: in a package something else depends on, no trait of a dependency brings in a "
                + "heavy package. The root asks `\(found.package)` for its trait `\(found.trait)`, which every "
                + "consumer then resolves; ask for it in a leaf."
        )
    }
}

internal func productHeavyDependencyFindings(
    _ graph: ManifestGraph
) -> [(position: AbsolutePosition, message: Swift::String)] {
    let statement =
        "[heavy dependency] [R1]: in a package something else depends on, no target but a test target links a heavy "
        + "package (a database driver, NIO or an HTTP server, a UI architecture library, a system C library), and "
        + "no target but a test target or a Test Support target links a Test Support."
    let reason =
        " SwiftPM resolves the dependencies of every product of a dependency, used or not, so it reaches every "
        + "consumer's `Package.resolved`; a test-only dependency reaches none. Move the code that names it into a leaf."
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []
    let invented =
        " Shipped code that links Test Support ships invented data; take what it needs from the other package's core, "
        + "or move the dependency into a test target."
    for target in graph.targets where target.kind != .test {
        if !productIsTestSupport(target.name) {
            for edge in target.edges {
                let support: Swift::String? =
                    switch edge.reference {
                    case .target(let name): productIsTestSupport(name) ? "`\(name)`" : nil
                    case .product(let name, let package): productIsTestSupport(name) ? "`\(name)` of `\(package)`" : nil
                    }
                guard let support else { continue }
                findings.append((edge.position, statement + " `\(target.name)` links \(support)." + invented))
            }
        }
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
