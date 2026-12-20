public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `platform layer import` = Lint.Rule(
        id: "platform layer import",
        default: .warning,
        controls: [
            .init(
                id: "platform layer import direct policy module",
                source: "import POSIX_Kernel",
                path: "Sources/Consumer Core/DirectPolicyImport.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "platform layer import unifier surface",
                source: "import Kernel",
                path: "Sources/Consumer Core/KernelImport.swift",
                expectation: .clean
            ),
            .init(
                id: "platform layer import iso 9945 utility namespace",
                source: "public import ISO_9945\npublic import ISO_9945_Utility\nlet name: ISO_9945.Utility.Name? = nil",
                path: "Sources/Consumer Core/UtilityImport.swift",
                expectation: .clean
            ),
            .init(
                id: "platform layer import iso 9945 glob namespace",
                source: "public import ISO_9945\npublic import ISO_9945_Glob\nlet glob = ISO_9945.Glob.self",
                path: "Sources/Consumer Core/GlobImport.swift",
                expectation: .clean
            ),
            .init(
                id: "platform layer import iso 9945 incidental kernel text",
                source: "public import ISO_9945\npublic import ISO_9945_Utility\n// ISO_9945.Kernel is not used here\nlet note = \"ISO_9945.Kernel\"\nlet name: ISO_9945.Utility.Name? = nil",
                path: "Sources/Consumer Core/IncidentalText.swift",
                expectation: .clean
            ),
            .init(
                id: "platform layer import iso 9945 kernel use",
                source: "public import ISO_9945\npublic import ISO_9945_Utility\nlet kernel: ISO_9945.Kernel? = nil",
                path: "Sources/Consumer Core/KernelUse.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "platform layer import iso 9945 kernel use with whitespace",
                source: "public import ISO_9945\npublic import ISO_9945_Utility\nlet name: ISO_9945.Utility.Name? = nil\nlet kernel = ISO_9945\n    .Kernel.self",
                path: "Sources/Consumer Core/KernelWhitespace.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "platform layer import iso 9945 kernel use with module selector",
                source: "public import ISO_9945\npublic import ISO_9945_Utility\nlet kernel: ISO_9945::ISO_9945.Kernel? = nil",
                path: "Sources/Consumer Core/KernelSelector.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "platform layer import iso 9945 utility import without use",
                source: "public import ISO_9945\npublic import ISO_9945_Utility\nlet value = 1",
                path: "Sources/Consumer Core/UnusedUtility.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "platform layer import iso 9945 unrelated core member",
                source: "public import ISO_9945\npublic import ISO_9945_Utility\nlet name: ISO_9945.Utility.Name? = nil\nlet other: ISO_9945.Errno? = nil",
                path: "Sources/Consumer Core/UnrelatedCore.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "platform layer import test boundary",
                source: "import POSIX_Kernel",
                path: "Tests/Consumer Tests/PolicyFixture.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            guard !platformLayerImportIsInsidePlatformStackPackage(source.file.name.path) else {
                return []
            }
            guard !platformLayerImportIsOutsideMainTarget(source.path.underlying) else {
                return []
            }
            guard !platformLayerImportIsPackageManifest(source.file.name.path) else {
                return []
            }
            guard !platformLayerImportIsInsideHiddenDirectory(source.path.underlying) else {
                return []
            }
            let imports = PlatformLayerImportCollector.collect(in: source.tree)
            return PlatformLayerImport.matches(
                in: source.tree,
                source: source.file,
                severity: severity,
                converter: source.converter,
                exempt: platformLayerImportSpecNamespaceExemption(
                    imports: imports.modules,
                    members: imports.namespaceMembers
                )
            )
        }
    )
}

@usableFromInline
internal let platformLayerImportMessage: Swift::String =
    "[platform layer import] [PLAT-ARCH-008]: non-platform-stack source "
    + "imports a platform-specific L2-spec or L3-policy module directly. "
    + "Consumers MUST import the L3-unifier surface (`import Kernel`, "
    + "`import IO`, etc.), never `Apple_Darwin`, "
    + "`Linux_Kernel`, `Microsoft_Windows_32`, `ISO_9945`, "
    + "`Darwin_Kernel`, `Linux`, `Windows_Kernel`, `POSIX` or `POSIX_Kernel`. "
    + "The platform stack (L1 platform atoms, L2 spec, L3-policy, "
    + "L3-unifier, `swift-file-system`) exists precisely so the rest of the "
    + "ecosystem doesn't need these imports."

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
