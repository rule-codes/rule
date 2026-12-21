public import Lint
internal import Linter_Rule_Scope
internal import Rule_Linter_Rule_Adapter
internal import SwiftSyntax

extension Lint.Rule {
    public static let `foundation import` = Lint.Rule(
        id: "foundation import",
        default: .warning,
        controls: [
            .init(
                id: "foundation import main target",
                source: "import Foundation",
                path: "Sources/Foundation Core/FoundationImport.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "foundation import public import",
                source: "public import Foundation",
                path: "Sources/Foundation Core/PublicImport.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "foundation import exported import",
                source: "@_exported import Foundation",
                path: "Sources/Foundation Core/ExportedImport.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "foundation import networking module",
                source: "import FoundationNetworking",
                path: "Sources/Foundation Core/NetworkingImport.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "foundation import xml module",
                source: "import FoundationXML",
                path: "Sources/Foundation Core/XMLImport.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "foundation import essentials module",
                source: "import FoundationEssentials",
                path: "Sources/Foundation Core/EssentialsImport.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "foundation import scoped declaration import",
                source: "import struct Foundation.Date",
                path: "Sources/Foundation Core/ScopedImport.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "foundation import test target",
                source: "import Foundation",
                path: "Tests/Foundation Core Tests/FoundationImport.swift",
                expectation: .clean
            ),
            .init(
                id: "foundation import nested package test target",
                source: "import Foundation",
                path: "Nested/Tests/Foundation Core Tests/FoundationImport.swift",
                expectation: .clean
            ),
            .init(
                id: "foundation import package manifest",
                source: "import Foundation",
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "foundation import unrelated module",
                source: "import Binary",
                path: "Sources/Foundation Core/BinaryPrimitivesImport.swift",
                expectation: .clean
            ),
            .init(
                id: "foundation import integration target",
                source: "import Foundation",
                path: "Sources/Foundation Foundation Integration/FoundationImport.swift",
                expectation: .clean
            ),
            .init(
                id: "foundation import extensions target",
                source: "public import Foundation",
                path: "Sources/Foundation Extensions/FoundationImport.swift",
                expectation: .clean
            ),
            .init(
                id: "foundation import extensions name is exact",
                source: "import Foundation",
                path: "Sources/Foundation Extensions Core/FoundationImport.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "foundation import platform glue target",
                source: "import Foundation",
                path: "Sources/SQLite CloudKit/FoundationImport.swift",
                expectation: .clean
            ),
            .init(
                id: "foundation import framework named target",
                source: "import Foundation",
                path: "Sources/CloudKit/FoundationImport.swift",
                expectation: .clean
            ),
            .init(
                id: "foundation import non glue target",
                source: "import Foundation",
                path: "Sources/SQLite Cloud/FoundationImport.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "foundation import package plugin",
                source: "import Foundation\nimport PackagePlugin",
                path: "Sources/Foundation Stamp/Stamp.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard !foundationImportIsInsideFoundationIntegrationTarget(source.file.name.path) else {
                return []
            }
            guard !Lint.Framework.isGlue(at: Lint.Source.Path(source.file.name.path)) else {
                return []
            }
            guard !foundationImportIsPackagePlugin(source.tree) else {
                return []
            }
            guard !foundationImportIsOutsideMainTarget(source.file.name.path) else {
                return []
            }
            guard !foundationImportIsPackageManifest(source.file.name.path) else {
                return []
            }
            return Lint.Syntax.collect(
                ImportDeclSyntax.self,
                in: source.tree,
                where: { node in
                    foundationImportIsFoundationModule(node.path.trimmedDescription)
                }
            ).map { node in
                source.record(
                    at: node.path.positionAfterSkippingLeadingTrivia,
                    severity: severity,
                    identifier: "foundation import",
                    message: foundationImportMessage
                )
            }
        }
    )
}

private let foundationIntegrationTargetSuffix: Swift::String = " Foundation Integration"

private func foundationImportIsInsideFoundationIntegrationTarget(
    _ filePath: Swift::String
) -> Swift::Bool {
    let components = filePath.split(separator: "/", omittingEmptySubsequences: true)
    guard components.count > 1 else { return false }
    return components.dropLast().contains {
        $0.hasSuffix(foundationIntegrationTargetSuffix) || $0 == foundationExtensionsTarget
    }
}

private let foundationExtensionsTarget: Swift::String = "Foundation Extensions"

private let foundationImportNonMainTargetRoots: [Swift::String] = [
    "Tests",
    "Experiments",
    "Examples",
]

private func foundationImportIsOutsideMainTarget(_ filePath: Swift::String) -> Swift::Bool {
    let components = filePath.split(separator: "/", omittingEmptySubsequences: true)
    guard components.count > 1 else { return false }
    return components.dropLast().contains { component in
        foundationImportNonMainTargetRoots.contains(Swift::String(component))
    }
}

private func foundationImportIsPackageManifest(_ filePath: Swift::String) -> Swift::Bool {
    guard let filename = filePath.split(separator: "/", omittingEmptySubsequences: true).last
    else { return false }
    if filename == "Package.swift" { return true }
    return filename.hasPrefix("Package@swift-") && filename.hasSuffix(".swift")
}

private func foundationImportIsPackagePlugin(_ tree: SourceFileSyntax) -> Swift::Bool {
    !Lint.Syntax.collect(
        ImportDeclSyntax.self,
        in: tree,
        where: { $0.path.trimmedDescription == "PackagePlugin" }
    ).isEmpty
}

@usableFromInline
internal let foundationImportMessage: Swift::String =
    "[foundation import] [ARCH-LAYER-007]: no package's main target may import "
    + "the Foundation module family (`Foundation`, `FoundationEssentials`, "
    + "`FoundationNetworking`, `FoundationXML`), whatever the package's class. "
    + "Use rule.codes atoms (`Time`, "
    + "`Binary`, etc.) instead. Foundation-adjacent interop belongs in "
    + "a separately-declared `* Foundation Integration` subtarget that consumers "
    + "opt into, never the main target; foundation-extensions' `Foundation "
    + "Extensions` target is the one exception. A file of a package plugin "
    + "(it imports `PackagePlugin`) is not reported: a plugin can take no package's library, "
    + "and `PluginContext` hands it Foundation's `URL`."

private let foundationModuleFamily: Swift::Set<Swift::String> = [
    "Foundation",
    "FoundationEssentials",
    "FoundationNetworking",
    "FoundationXML",
]

private func foundationImportIsFoundationModule(_ pathText: Swift::String) -> Swift::Bool {
    let firstComponent = pathText.split(separator: ".").first.map(Swift::String.init) ?? pathText
    return foundationModuleFamily.contains(firstComponent)
}
