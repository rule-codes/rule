#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Adapter
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `foundation import` = Lint.Rule(.`foundation import`) { source in
            guard !foundationImportIsInsideFoundationIntegrationTarget(source.file.name.id) else {
                return []
            }
            guard (try? Path::Path(validating: source.file.name.id)).map(Lint.Framework.isGlue(at:)) != true else {
                return []
            }
            guard !foundationImportIsPackagePlugin(source.tree) else {
                return []
            }
            guard !foundationImportIsOutsideMainTarget(source.file.name.id) else {
                return []
            }
            guard !foundationImportIsPackageManifest(source.file.name.id) else {
                return []
            }
            return Lint.Syntax.collect(
                ImportDeclSyntax.self,
                in: source.tree,
                where: { node in
                    foundationImportIsFoundationModule(node.path.trimmedDescription)
                }
            ).map { Lint.Rule.Site($0.path) }
        }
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
#endif
