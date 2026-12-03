internal import Institute_Linter_Rule_Manifest
public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// R3, R5, R6, G4: a package nested in a product's repository (a leaf) exists only for a heavy set, so its manifest
    /// links at least one heavy package; and its folder and its package share the repository's name, dots as hyphens,
    /// plus `-app`, `-server`, `-film` or `-cli`. The repository's name is the one the leaf gives its root in
    /// `.package(name: "<repository>", path: "..")`. Not judged here: that a leaf names no repository that depends on
    /// its root and no second product, and that no manifest names a leaf's product (SwiftPM refuses that by itself).
    public static let `nested package` = Lint.Rule(
        id: "nested package",
        default: .warning,
        controls: [
            .init(
                id: "nested package with no heavy package",
                source: "let package = Package(name: \"census-app\", dependencies: [.package(name: \"census\", "
                    + "path: \"..\")], targets: [.target(name: \"Census App\", dependencies: ["
                    + ".product(name: \"Census\", package: \"census\")])])",
                path: "census-app/Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "nested package named for another repository",
                source: "let package = Package(name: \"law-server\", dependencies: [.package(name: \"census\", "
                    + "path: \"..\"), .package(url: \"https://github.com/rule-codes/postgresql\", branch: \"main\")], "
                    + "targets: [.target(name: \"Census Server\", dependencies: ["
                    + ".product(name: \"PostgreSQL\", package: \"postgresql\")])])",
                path: "law-server/Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "nested package server leaf",
                source: "let package = Package(name: \"census-server\", dependencies: [.package(name: \"census\", "
                    + "path: \"..\"), .package(url: \"https://github.com/rule-codes/postgresql\", branch: \"main\")], "
                    + "targets: [.target(name: \"Census Server\", dependencies: ["
                    + ".product(name: \"PostgreSQL\", package: \"postgresql\")])])",
                path: "census-server/Package.swift",
                expectation: .clean
            ),
            .init(
                id: "nested package root manifest",
                source: "let package = Package(name: \"census\", targets: [.target(name: \"Census\")])",
                path: "Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            let relative = ManifestPackageSources.relative(source).split(separator: "/").map(Swift::String.init)
            let folder = relative.count >= 2 ? relative[relative.count - 2] : nil
            return Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "nested package") { graph in
                guard let folder else { return nil }
                return productNestedPackageFindings(graph, folder: folder)
            }
        }
    )
}

internal func productNestedPackageFindings(
    _ graph: ManifestGraph,
    folder: Swift::String
) -> [(position: AbsolutePosition, message: Swift::String)] {
    let statement =
        "[nested package] [R3]: a package nested in a product's repository is a leaf: it exists only for a heavy set, "
        + "and its folder and package are named for the repository plus `-app`, `-server`, `-film` or `-cli`."
    guard let position = graph.namePosition else { return [] }
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []
    let heavy =
        graph.dependencies.contains { productHeavyPackages.contains($0.identity) }
        || graph.targets.contains { target in
            target.c && target.kind == .other
                || target.edges.contains { edge in
                    guard case .product(let name, let package) = edge.reference else { return false }
                    return productIsHeavy(name, of: package)
                }
        }
    if !heavy {
        findings.append(
            (
                position,
                statement + " `\(graph.name ?? folder)` links no heavy package; fold its targets into the root, "
                    + "or remove the leaf."
            )
        )
    }
    let name = graph.name ?? ""
    let suffix = ["-app", "-server", "-film", "-cli"].first { name.hasSuffix($0) }
    let repository = graph.dependencies.first { $0.path == ".." }?.name
    var wanted: [Swift::String] = []
    if let repository {
        wanted = ["-app", "-server", "-film", "-cli"].map { repository.replacingDots() + $0 }
    }
    if name != folder || suffix == nil || (!wanted.isEmpty && !wanted.contains(name)) {
        let expected =
            repository.map { "`\($0.replacingDots())-app`, `-server`, `-film` or `-cli`" }
            ?? "the repository's name plus `-app`, `-server`, `-film` or `-cli`"
        findings.append(
            (
                position,
                statement + " The folder `\(folder)` holds the package `\(name)`; name both \(expected)."
            )
        )
    }
    return findings
}

extension Swift::String {
    fileprivate func replacingDots() -> Swift::String {
        Swift::String(map { $0 == "." ? "-" : $0 })
    }
}
