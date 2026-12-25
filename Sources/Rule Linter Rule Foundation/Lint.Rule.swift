#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Adapter
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `foundation import` = Lint.Rule(.`foundation import`) { source in
            guard !foundationImportIsInsideFoundationIntegrationTarget(source.address) else {
                return []
            }
            guard (try? Path::Path(validating: source.file.name.id)).map(Lint.Framework.isGlue(at:)) != true else {
                return []
            }
            guard !foundationImportIsPackagePlugin(source.tree) else {
                return []
            }
            guard !foundationImportIsOutsideMainTarget(source.address) else {
                return []
            }
            guard !Lint.Rule.Scope.File.isManifest(source.path) else {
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
        _ file: Path::Path
    ) -> Swift::Bool {
        let filePath = file.portable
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

    private func foundationImportIsOutsideMainTarget(_ file: Path::Path) -> Swift::Bool {
        let filePath = file.portable
        let components = filePath.split(separator: "/", omittingEmptySubsequences: true)
        guard components.count > 1 else { return false }
        return components.dropLast().contains { component in
            foundationImportNonMainTargetRoots.contains(Swift::String(component))
        }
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
