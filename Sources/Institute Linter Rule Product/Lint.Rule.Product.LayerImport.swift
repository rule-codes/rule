internal import Institute_Linter_Rule_Manifest
public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// L7, X5: a test target in a product's root depends on no adapter that only a leaf may hold: a target or product
    /// whose last word is `WebKit`, `CloudKit`, `AppKit`, `UIKit` or `SwiftUI`. A root's tests never use a leaf.
    public static let `layer import` = Lint.Rule(
        id: "layer import",
        default: .warning,
        controls: [
            .init(
                id: "layer import root test on a swiftui adapter",
                source: "let package = Package(name: \"census\", targets: [.target(name: \"Census\"), "
                    + ".testTarget(name: \"Census Tests\", dependencies: [\"Census\", "
                    + ".product(name: \"Feature SwiftUI\", package: \"feature\")])])",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "layer import root test on the core",
                source: "let package = Package(name: \"census\", targets: [.target(name: \"Census\"), "
                    + ".testTarget(name: \"Census Tests\", dependencies: [\"Census\", "
                    + ".product(name: \"Feature Test Support\", package: \"feature\")])])",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "layer import leaf test",
                source: "let package = Package(name: \"census-app\", dependencies: [.package(name: \"census\", "
                    + "path: \"..\")], targets: [.testTarget(name: \"Census SwiftUI Tests\", dependencies: ["
                    + "\"Census SwiftUI\"]), .target(name: \"Census SwiftUI\")])",
                path: "census-app/Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            let nested = !manifestIsRootManifest(source)
            return Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "layer import") { graph in
                guard !nested, !graph.dependencies.contains(where: { $0.path == ".." }) else { return nil }
                return graph.targets.filter { $0.kind == .test }.flatMap { target in
                    target.edges.compactMap { edge -> (position: AbsolutePosition, message: Swift::String)? in
                        let name: Swift::String
                        switch edge.reference {
                        case .target(let target): name = target
                        case .product(let product, _): name = product
                        }
                        guard let last = name.split(separator: " ").last.map(Swift::String.init),
                            productLeafAdapters.contains(last)
                        else { return nil }
                        return (
                            edge.position,
                            "[layer import] [L7]: a test target in a product's root depends on no adapter that only a "
                                + "leaf may hold (WebKit, CloudKit, AppKit, UIKit, SwiftUI). `\(target.name)` depends "
                                + "on `\(name)`; test it in the leaf that holds it."
                        )
                    }
                }
            }
        }
    )
}

/// The last words of an adapter that only a leaf may hold.
internal let productLeafAdapters: Swift::Set<Swift::String> = ["WebKit", "CloudKit", "AppKit", "UIKit", "SwiftUI"]
