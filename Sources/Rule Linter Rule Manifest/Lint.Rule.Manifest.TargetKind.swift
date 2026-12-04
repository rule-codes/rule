public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    /// I6: a library package holds library targets and their tests, plus only a C target named `… Shims`, a dynamic
    /// library product where the mechanism needs one, and an executable target as a test fixture that no product
    /// vends. A library package is one with a primary product, a library named for the package. A product's leaf, a
    /// package that names its root by `path: ".."`, is not a library package: its server or command is its
    /// purpose. Not judged here: whether the README gives the reason for a dynamic product, and whether a `… Shims`
    /// target holds logic.
    public static let `target kind` = Lint.Rule(
        id: "target kind",
        default: .warning,
        controls: [
            .init(
                id: "target kind c target not named shims",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"])], targets: ["
                    + ".target(name: \"Owner\", dependencies: [\"COwner\"]), "
                    + ".target(name: \"COwner\", publicHeadersPath: \"include\")])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "target kind dynamic library product",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", type: .dynamic, targets: [\"Owner\"])], targets: ["
                    + ".target(name: \"Owner\")])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "target kind vended executable",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                    + ".executable(name: \"owner\", targets: [\"Owner Tool\"])], targets: ["
                    + ".target(name: \"Owner\"), .executableTarget(name: \"Owner Tool\", dependencies: [\"Owner\"])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "target kind shims and a fixture executable",
                source: "let package = Package(name: \"swift-owner\", products: ["
                    + ".library(name: \"Owner\", targets: [\"Owner\"])], targets: ["
                    + ".target(name: \"Owner\", dependencies: [\"Owner Shims\"]), "
                    + ".target(name: \"Owner Shims\", publicHeadersPath: \"include\"), "
                    + ".executableTarget(name: \"Owner Fixture\"), "
                    + ".testTarget(name: \"Owner Tests\", dependencies: [\"Owner\", \"Owner Fixture\"])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "target kind tool package",
                source: "let package = Package(name: \"owner-tool\", products: ["
                    + ".executable(name: \"owner\", targets: [\"Owner Tool\"])], targets: ["
                    + ".executableTarget(name: \"Owner Tool\")])",
                path: "Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "target kind product leaf",
                source: "let package = Package(name: \"census-server\", products: ["
                    + ".library(name: \"Census Server\", targets: [\"Census Server\"]), "
                    + ".executable(name: \"census\", targets: [\"census-server\"])], dependencies: ["
                    + ".package(name: \"census\", path: \"..\")], targets: [.target(name: \"Census Server\"), "
                    + ".executableTarget(name: \"census-server\")])",
                path: "Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "target kind outside manifest",
                source: "let product = Product.library(name: \"Owner\", type: .dynamic, targets: [\"Owner\"])",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            let root = Lint.Scope.File.root(of: source)
            return Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "target kind") { graph in
                guard graph.primaryProduct != nil, !graph.dependencies.contains(where: { $0.path == ".." }) else {
                    return nil
                }
                return manifestTargetKindFindings(graph) { target in
                    guard let root else { return false }
                    return Lint.Scope.File.isDirectory(root + "/" + target.directory + "/include")
                }
            }
        }
    )
}

internal let manifestTargetKindStatement: Swift::String =
    "[target kind] [I6]: a library package holds library targets and their tests, plus only a C target named "
    + "`… Shims` with no logic, a dynamic library product where the mechanism needs one, and an executable target "
    + "as a test fixture that no product vends."

/// The findings of `target kind` in `graph`, a library package. `headers` tells whether a target's folder on disk
/// holds an `include` folder.
internal func manifestTargetKindFindings(
    _ graph: ManifestGraph,
    headers: (ManifestGraph.Target) -> Swift::Bool
) -> [(position: AbsolutePosition, message: Swift::String)] {
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []
    for target in graph.targets where target.kind != .test && (target.c || (target.kind == .regular && headers(target))) {
        guard !target.name.hasSuffix(" Shims") else { continue }
        findings.append(
            (
                target.position,
                manifestTargetKindStatement + " `\(target.name)` is a C target; name it `… Shims` and keep logic "
                    + "out of it, or move the C code into a package of its own."
            )
        )
    }
    for product in graph.products where product.dynamic {
        findings.append(
            (
                product.position,
                manifestTargetKindStatement + " `\(product.name)` is a dynamic library. Where the mechanism needs "
                    + "one, state the reason among the README's laws and suppress this finding with it; otherwise "
                    + "drop `type: .dynamic`."
            )
        )
    }
    for product in graph.executables {
        findings.append(
            (
                product.position,
                manifestTargetKindStatement + " The product `\(product.name)` vends an executable; a tool people "
                    + "run is its own package. Keep a fixture executable without a product."
            )
        )
    }
    return findings
}
