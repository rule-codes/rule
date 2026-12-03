public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// I5: `<Thing> Test Support` depends on its own package's targets and on other packages' Test Support products
    /// only, and only test targets depend on a Test Support target or product.
    public static let `test support dependency` = Lint.Rule(
        id: "test support dependency",
        default: .warning,
        controls: [
            .init(
                id: "test support dependency on a library product",
                source: "let package = Package(name: \"swift-owner\", targets: ["
                    + ".target(name: \"Owner\"), "
                    + ".target(name: \"Owner Test Support\", dependencies: [.target(name: \"Owner\"), "
                    + ".product(name: \"Glob\", package: \"swift-glob\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "test support dependency on own targets and other test support",
                source: "let package = Package(name: \"swift-owner\", targets: ["
                    + ".target(name: \"Owner\"), "
                    + ".target(name: \"Owner Test Support\", dependencies: [\"Owner\", "
                    + ".product(name: \"Glob Test Support\", package: \"swift-glob\")]), "
                    + ".testTarget(name: \"Owner Tests\", dependencies: [\"Owner\", \"Owner Test Support\"])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "test support dependency of a library target",
                source: "let package = Package(name: \"swift-owner\", targets: ["
                    + ".target(name: \"Owner\", dependencies: [.product(name: \"Glob Test Support\", "
                    + "package: \"swift-glob\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "test support dependency outside manifest",
                source: "let dependency = Target.Dependency.product(name: \"Glob Test Support\", package: \"swift-glob\")",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "test support dependency") {
                manifestTestSupportDependencyFindings($0)
            }
        }
    )
}

internal let manifestTestSupportDependencyStatement: Swift::String =
    "[test support dependency] [I5]: `<Thing> Test Support` depends on its own package's targets and on other "
    + "packages' Test Support products only, and only test targets depend on it."

internal func manifestIsTestSupport(_ name: Swift::String) -> Swift::Bool {
    name == "Test Support" || name.hasSuffix(" Test Support")
}

internal func manifestTestSupportDependencyFindings(
    _ graph: ManifestGraph
) -> [(position: AbsolutePosition, message: Swift::String)] {
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []
    for target in graph.targets where target.kind != .test {
        let support = manifestIsTestSupport(target.name)
        for edge in target.edges {
            switch edge.reference {
            case .target(let name):
                guard !support, manifestIsTestSupport(name) else { continue }
                findings.append(
                    (
                        edge.position,
                        manifestTestSupportDependencyStatement
                            + " `\(target.name)` is not a test target and depends on `\(name)`; move what it needs "
                            + "into a library target, or the dependency into a test target."
                    )
                )

            case .product(let name, let package):
                if support, !manifestIsTestSupport(name) {
                    findings.append(
                        (
                            edge.position,
                            manifestTestSupportDependencyStatement
                                + " `\(target.name)` depends on `\(name)` of `\(package)`, which is not a Test "
                                + "Support product; take what it needs through `\(package)`'s Test Support, or "
                                + "leave it to the tests."
                        )
                    )
                } else if !support, manifestIsTestSupport(name) {
                    findings.append(
                        (
                            edge.position,
                            manifestTestSupportDependencyStatement
                                + " `\(target.name)` is not a test target and depends on `\(name)` of `\(package)`; "
                                + "shipped code that links Test Support ships invented data."
                        )
                    )
                }
            }
        }
    }
    return findings
}
