#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `platform layer import` = Lint.Rule(.`platform layer import`) { source in
            guard !platformLayerImportIsInsidePlatformStackPackage(source.file.name.id) else {
                return []
            }
            guard !platformLayerImportIsOutsideMainTarget(source.path.underlying) else {
                return []
            }
            guard !platformLayerImportIsPackageManifest(source.file.name.id) else {
                return []
            }
            guard !platformLayerImportIsInsideHiddenDirectory(source.path.underlying) else {
                return []
            }
            let imports = PlatformLayerImportCollector.collect(in: source.tree)
            return PlatformLayerImport.found(
                in: source.tree,
                exempt: platformLayerImportSpecNamespaceExemption(
                    imports: imports.modules,
                    members: imports.namespaceMembers
                )
            )
        }
    }

    internal let platformLayerImportForbiddenModules: [Swift::String: Swift::String] = [
        "Apple_Darwin": "apple-darwin",
        "Linux_Kernel": "linux-kernel",
        "Microsoft_Windows_32": "microsoft-windows-32",
        "ISO_9945": "iso-9945",
        "Darwin_Kernel": "darwin",
        "Linux": "linux",
        "Windows_Kernel": "windows",
        "POSIX": "posix",
        "POSIX_Kernel": "posix",
    ]

    internal let platformLayerImportPlatformStackPackages: Swift::Set<Swift::String> = [
        "kernel",
        "cpu",
        "darwin",
        "linux",
        "windows",
        "iso-9945",
        "apple-darwin",
        "linux-kernel",
        "microsoft-windows-32",
        "windows-standard",
        "posix",
        "strings",
        "paths",
        "ascii",
        "systems",
        "io",
        "threads",
        "environment",
        "file-system",
    ]

    private func platformLayerImportIsInsidePlatformStackPackage(
        _ filePath: Swift::String
    ) -> Swift::Bool {
        let components = filePath.split(separator: "/", omittingEmptySubsequences: true)
        guard components.count > 1 else { return false }
        return components.dropLast().contains { component in
            let name = component.hasPrefix("swift-") ? component.dropFirst("swift-".count) : component
            return platformLayerImportPlatformStackPackages.contains(Swift::String(name))
        }
    }

    private let platformLayerImportNonMainTargetRoots: [Swift::String] = [
        "Tests",
        "Experiments",
        "Examples",
    ]

    private func platformLayerImportIsOutsideMainTarget(_ filePath: Swift::String) -> Swift::Bool {
        let components = filePath.split(separator: "/", omittingEmptySubsequences: true)
        guard components.count > 1 else { return false }
        return components.dropLast().contains { component in
            platformLayerImportNonMainTargetRoots.contains(Swift::String(component))
        }
    }

    private func platformLayerImportIsPackageManifest(_ filePath: Swift::String) -> Swift::Bool {
        guard let filename = filePath.split(separator: "/", omittingEmptySubsequences: true).last
        else { return false }
        if filename == "Package.swift" { return true }
        return filename.hasPrefix("Package@swift-") && filename.hasSuffix(".swift")
    }

    private func platformLayerImportIsInsideHiddenDirectory(_ filePath: Swift::String) -> Swift::Bool {
        let components = filePath.split(separator: "/", omittingEmptySubsequences: true)
        return components.contains { $0.hasPrefix(".") }
    }

    internal let platformLayerImportSpecNamespaceModules: [Swift::String: Swift::String] = [
        "Utility": "ISO_9945_Utility",
        "Glob": "ISO_9945_Glob",
    ]

    internal func platformLayerImportSpecNamespaceExemption(
        imports: Swift::Set<Swift::String>,
        members: Swift::Set<Swift::String>
    ) -> Swift::Set<Swift::String> {
        let specUse =
            !members.isEmpty
            && members.allSatisfy { member in
                platformLayerImportSpecNamespaceModules[member].map { imports.contains($0) } ?? false
            }
        return specUse ? ["ISO_9945"] : []
    }

    internal enum PlatformLayerImportCollector {}

    extension PlatformLayerImportCollector {
        internal static func collect(
            in tree: SourceFileSyntax
        ) -> (modules: Swift::Set<Swift::String>, namespaceMembers: Swift::Set<Swift::String>) {
            var modules: Swift::Set<Swift::String> = []
            var namespaceMembers: Swift::Set<Swift::String> = []
            Lint.Syntax.walk(in: tree) { node in
                if let node = node.as(ImportDeclSyntax.self) {
                    let pathText = node.path.trimmedDescription
                    modules.insert(pathText.split(separator: ".").first.map(Swift::String.init) ?? pathText)
                    return .skipChildren
                }
                if let node = node.as(MemberTypeSyntax.self),
                    node.baseType.as(IdentifierTypeSyntax.self)?.name.text == "ISO_9945"
                {
                    namespaceMembers.insert(node.name.text)
                }
                if let node = node.as(MemberAccessExprSyntax.self),
                    node.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == "ISO_9945"
                {
                    namespaceMembers.insert(node.declName.baseName.text)
                }
                return .visitChildren
            }
            return (modules, namespaceMembers)
        }
    }

    internal func platformLayerImportForbiddenPackage(_ pathText: Swift::String) -> Swift::String? {
        let firstComponent = pathText.split(separator: ".").first.map(Swift::String.init) ?? pathText
        return platformLayerImportForbiddenModules[firstComponent]
    }
#endif
