internal import Institute_Linter_Rule_Manifest
public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    /// R3, R5, R6, G4: a package nested in a product's repository (a leaf) exists only for a heavy set, so its manifest
    /// links at least one heavy package; and its folder and its package share the repository's name, dots as hyphens,
    /// plus `-app`, `-server`, `-film` or `-cli`. The repository's name is the one the leaf gives its root in
    /// `.package(name: "<repository>", path: "..")`. A leaf names no repository that depends on its root, so no
    /// second product: such a dependency is found in its checkout, under the leaf's or the root's `.build/checkouts`
    /// or beside the repository, and one that is not checked out is not judged. That a leaf names its root alone by
    /// path is `path dependency`. Not judged: that no manifest names a leaf's product, which SwiftPM refuses. A leaf
    /// is also judged when it is linted on its own: its manifest names its root by `path: ".."`, the linted folder is
    /// the leaf's, and the folder above it the repository's.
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
                id: "nested package linted on its own",
                source: "let package = Package(name: \"wrong-name\", dependencies: [.package(name: \"census\", "
                    + "path: \"..\")], targets: [.target(name: \"Census App\", dependencies: ["
                    + ".product(name: \"Census\", package: \"census\")])])",
                path: "Package.swift",
                expectation: .findings(2)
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
            let nested = relative.count >= 2
            let linted = productRepositoryRoot(source)
            let folder =
                nested
                ? relative[relative.count - 2]
                : linted.flatMap { $0.split(separator: "/").last.map(Swift::String.init) }.flatMap { $0 == "." ? nil : $0 }
            let root = nested ? linted : linted.map { $0 + "/.." }
            let leaf = nested ? linted.map { $0 + "/" + relative.dropLast().joined(separator: "/") } : linted
            return Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "nested package") { graph in
                guard productManifestIsLeaf(nested: nested, graph) else { return nil }
                return productNestedPackageFindings(graph, folder: folder)
                    + productNestedPackageDependentFindings(graph, root: root, leaf: leaf)
            }
        }
    )
}

internal func productNestedPackageFindings(
    _ graph: ManifestGraph,
    folder: Swift::String?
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
                statement + " `\(graph.name ?? folder ?? "")` links no heavy package; fold its targets into the root, "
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
    if (folder.map { name != $0 } ?? false) || suffix == nil || (!wanted.isEmpty && !wanted.contains(name)) {
        let expected =
            repository.map { "`\($0.replacingDots())-app`, `-server`, `-film` or `-cli`" }
            ?? "the repository's name plus `-app`, `-server`, `-film` or `-cli`"
        findings.append(
            (
                position,
                statement + (folder.map { " The folder `\($0)` holds" } ?? " The leaf is") + " the package `\(name)`; "
                    + "name both \(expected)."
            )
        )
    }
    return findings
}

/// The folder of the repository that holds `source`: its absolute root, or the working directory when the linter reads
/// it as `./<path>`.
private func productRepositoryRoot(_ source: borrowing Lint.Source.Parsed) -> Swift::String? {
    if let root = Lint.Scope.File.root(of: source) { return root }
    let file = Swift::String(source.file.filePath.map { $0 == "\\" ? "/" : $0 })
    let relative = ManifestPackageSources.relative(source)
    guard !relative.isEmpty, file == "./" + relative else { return nil }
    return "."
}

/// The findings for the dependencies of a leaf that depend on its root, read from their checkouts.
internal func productNestedPackageDependentFindings(
    _ graph: ManifestGraph,
    root: Swift::String?,
    leaf: Swift::String?
) -> [(position: AbsolutePosition, message: Swift::String)] {
    guard let root, let leaf, let repository = graph.dependencies.first(where: { $0.path == ".." })?.name else {
        return []
    }
    return graph.dependencies.compactMap { dependency in
        guard dependency.path == nil else { return nil }
        let checkouts = [leaf + "/.build/checkouts/", root + "/.build/checkouts/", root + "/../"]
        guard let other = checkouts.lazy.compactMap({ ManifestPackageSources.graph(root: $0 + dependency.identity) }).first,
            other.dependencies.contains(where: { $0.identity == repository || $0.name == repository })
        else { return nil }
        return (
            dependency.position,
            "[nested package] [R6]: a leaf names no repository that depends on its root, and so no second product. "
                + "`\(dependency.identity)` depends on `\(repository)`; compose the two in a host repository "
                + "(`<organisation>-host`), which links both roots."
        )
    }
}

extension Swift::String {
    fileprivate func replacingDots() -> Swift::String {
        Swift::String(map { $0 == "." ? "-" : $0 })
    }
}
