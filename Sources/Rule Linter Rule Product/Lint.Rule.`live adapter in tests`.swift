public import Lint
internal import Lint_Rule_Scope
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `live adapter in tests` = Lint.Rule(
        id: "live adapter in tests",
        default: .warning,
        controls: [
            .init(
                id: "live adapter in tests a feature test that reaches the disk",
                source: "let package = Package(name: \"census\", targets: ["
                    + ".target(name: \"Census Disk\", dependencies: [.product(name: \"File System\", package: \"file-system\")]), "
                    + ".target(name: \"Census Feature\", dependencies: [\"Census Disk\"]), "
                    + ".testTarget(name: \"Census Feature Tests\", dependencies: [\"Census Feature\"])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "live adapter in tests the adapter's own suite",
                source: "let package = Package(name: \"census\", targets: ["
                    + ".target(name: \"Census Disk\", dependencies: [.product(name: \"File System\", package: \"file-system\")]), "
                    + ".testTarget(name: \"Census Disk Tests\", dependencies: [\"Census Disk\"])])",
                path: "Package.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            let root = Lint.Rule.Scope.File.root(of: source)
            return Lint.Rule.observation(manifest: source, severity: severity, identifier: "live adapter in tests") { graph in
                productLiveAdapterFindings(Product.Live(root: root, graph: graph))
            }
        }
    )
}

internal func productLiveAdapterFindings(_ live: Product.Live) -> [(position: AbsolutePosition, message: Swift::String)] {
    live.graph.targets.filter { $0.kind == .test }.compactMap { test in
        guard let path = live.path(from: test), let adapter = path.last, let reason = live.adapters[adapter] else { return nil }
        return (
            test.position,
            "[live adapter in tests] [X12]: a test takes a live dependency only where that dependency is what it tests. "
                + "`\(test.name)` reaches the live adapter `\(adapter)`, which uses \(reason): "
                + path.map { "`\($0)`" }.joined(separator: " → ")
                + ". Let the target it tests take the contract that `\(adapter)` implements, and give the test a test value of it; "
                + "`\(adapter) Tests` alone runs the adapter itself."
        )
    }
}
