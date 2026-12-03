internal import Institute_Linter_Rule_Manifest
public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// IS1: in a product's manifest (a root, a leaf, a host repository) `.defaultIsolation(MainActor.self)` sits only
    /// on an app leaf's UI targets (`SwiftUI`, `App`, `Intents`) and their tests, so in a nested package and never in
    /// a root manifest; every target enables `NonisolatedNonsendingByDefault` and `InferIsolatedConformances`; and the
    /// package states `swiftLanguageModes: [.v6]`. A setting in a `for target in package.targets` loop whose only condition is the
    /// target's type holds for every target.
    public static let `product isolation` = Lint.Rule(
        id: "product isolation",
        default: .warning,
        controls: [
            .init(
                id: "product isolation on a root target",
                source: "let package = Package(name: \"census\", targets: [.target(name: \"Census Feature\", "
                    + "swiftSettings: [.defaultIsolation(MainActor.self)])], swiftLanguageModes: [.v6])\n"
                    + "for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {\n"
                    + "    target.swiftSettings = (target.swiftSettings ?? []) + [\n"
                    + "        .enableUpcomingFeature(\"NonisolatedNonsendingByDefault\"),\n"
                    + "        .enableUpcomingFeature(\"InferIsolatedConformances\"),\n    ]\n}\n",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "product isolation missing features and mode",
                source: "let package = Package(name: \"census\", targets: [.target(name: \"Census\")])",
                path: "Package.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "product isolation on the swiftui target",
                source: "let package = Package(name: \"census-app\", targets: [.target(name: \"Census SwiftUI\", "
                    + "swiftSettings: [.defaultIsolation(MainActor.self)]), .target(name: \"Census App\")], "
                    + "swiftLanguageModes: [.v6])\n"
                    + "for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {\n"
                    + "    target.swiftSettings = (target.swiftSettings ?? []) + [\n"
                    + "        .enableUpcomingFeature(\"NonisolatedNonsendingByDefault\"),\n"
                    + "        .enableUpcomingFeature(\"InferIsolatedConformances\"),\n    ]\n}\n",
                path: "census-app/Package.swift",
                expectation: .clean
            ),
            .init(
                id: "product isolation on an app-named root target",
                source: "let package = Package(name: \"census\", targets: [.target(name: \"Census App\", "
                    + "swiftSettings: [.defaultIsolation(MainActor.self)])], swiftLanguageModes: [.v6])\n"
                    + "for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {\n"
                    + "    target.swiftSettings = (target.swiftSettings ?? []) + [\n"
                    + "        .enableUpcomingFeature(\"NonisolatedNonsendingByDefault\"),\n"
                    + "        .enableUpcomingFeature(\"InferIsolatedConformances\"),\n    ]\n}\n",
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "product isolation outside manifest",
                source: "let setting = SwiftSetting.defaultIsolation(MainActor.self)",
                path: "Sources/Fixture/Fixture.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            let settings = ProductSettingsVisitor(viewMode: .sourceAccurate)
            settings.walk(source.tree)
            let nested = !manifestIsRootManifest(source)
            return Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "product isolation") {
                productIsolationFindings($0, settings: settings, leaf: productManifestIsLeaf(nested: nested, $0))
            }
        }
    )
}

internal func productIsolationFindings(
    _ graph: ManifestGraph,
    settings: ProductSettingsVisitor,
    leaf: Swift::Bool
) -> [(position: AbsolutePosition, message: Swift::String)] {
    let statement =
        "[product isolation] [IS1]: every target of a product is Swift 6 mode with `NonisolatedNonsendingByDefault` "
        + "and `InferIsolatedConformances`, and `.defaultIsolation(MainActor.self)` sits only on an app leaf's UI "
        + "targets (`SwiftUI`, `App`, `Intents`) and their tests."
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []
    if !settings.languageModeSix, let position = graph.namePosition {
        findings.append((position, statement + " The package does not state `swiftLanguageModes: [.v6]`."))
    }
    for target in graph.targets where target.kind != .macro && target.kind != .other {
        let own = settings.targets[target.name] ?? ProductSettingsVisitor.Settings()
        let interface = leaf && productIsInterfaceTarget(target.name)
        if (own.mainActor || settings.global.mainActor), !interface {
            findings.append(
                (
                    target.position,
                    statement + " `\(target.name)` is not an app leaf's UI target and is under default MainActor "
                        + "isolation, which pins every client of it to the main actor."
                )
            )
        }
        let features = own.features.union(settings.global.features)
        let missing = ["NonisolatedNonsendingByDefault", "InferIsolatedConformances"].filter { !features.contains($0) }
        if !missing.isEmpty {
            findings.append(
                (
                    target.position,
                    statement + " `\(target.name)` does not enable " + missing.map { "`\($0)`" }.joined(separator: " or ")
                        + "."
                )
            )
        }
    }
    return findings
}

/// Whether `name` is an app leaf's UI target or a test of one: its role, before a `Tests`, is `SwiftUI`, `App` or
/// `Intents`.
internal func productIsInterfaceTarget(_ name: Swift::String) -> Swift::Bool {
    var words = name.split(separator: " ").map(Swift::String.init)
    if words.last == "Tests" { words.removeLast() }
    return words.last.map(ProductPlace.interfaceRoles.contains) ?? false
}
