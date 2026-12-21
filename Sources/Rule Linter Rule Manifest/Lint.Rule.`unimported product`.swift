internal import File_System
public import Lint
internal import Linter_Rule_Scope
internal import SwiftParser
internal import SwiftSyntax

extension Lint.Rule {
    public static let `unimported product` = Lint.Rule(
        id: "unimported product",
        default: .warning,
        controls: [
            .init(
                id: "unimported product no source imports it",
                source: """
                    import PackageDescription

                    let package = Package(
                        name: "Fixture",
                        dependencies: [.package(url: "https://github.com/rule-codes/time", branch: "main")],
                        targets: [.target(name: "Fixture", dependencies: [.product(name: "Time", package: "time")])]
                    )
                    """,
                path: "Package.swift",
                expectation: .findings(1),
                files: ["Sources/Fixture/Fixture.swift": "import Foundation"]
            ),
            .init(
                id: "unimported product a source imports it",
                source: """
                    import PackageDescription

                    let package = Package(
                        name: "Fixture",
                        dependencies: [.package(url: "https://github.com/rule-codes/time", branch: "main")],
                        targets: [.target(name: "Fixture", dependencies: [.product(name: "Time", package: "time")])]
                    )
                    """,
                path: "Package.swift",
                expectation: .clean,
                files: ["Sources/Fixture/Fixture.swift": "public import Time"]
            ),
            .init(
                id: "unimported product a macro product is not imported",
                source: """
                    import PackageDescription

                    let package = Package(
                        name: "Fixture",
                        dependencies: [.package(url: "https://github.com/rule-codes/coder", branch: "main")],
                        targets: [.target(name: "Fixture", dependencies: [.product(name: "Coder Macros", package: "coder")])]
                    )
                    """,
                path: "Package.swift",
                expectation: .clean,
                files: ["Sources/Fixture/Fixture.swift": "import Foundation"]
            ),
            .init(
                id: "unimported product absent materialized sources",
                source: """
                    import PackageDescription

                    let package = Package(
                        name: "Fixture",
                        targets: [.target(name: "Fixture", dependencies: [.product(name: "Time", package: "time")])]
                    )
                    """,
                path: "/Controls/UnimportedProduct/Package.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            unimportedProductFindings(source: source, severity: severity)
        }
    )
}

internal func unimportedProductFindings(
    source: borrowing Lint.Source.Parsed,
    severity: Diagnostic.Severity
) -> [Diagnostic.Record] {
    let runPath = Swift::String(describing: source.path)
    guard runPath == "Package.swift" || runPath.hasSuffix("/Package.swift") else { return [] }
    let filePath = source.file.name.path
    let root = filePath.hasSuffix("/Package.swift") ? Swift::String(filePath.dropLast("/Package.swift".count)) : ""
    let onDisk = !root.isEmpty && Lint.Rule.Scope.File.isDirectory(root)

    let manifest = PackageTargetImportEdgeManifestVisitor(tree: source.tree).manifest
    var members: [Swift::String: Swift::Set<Swift::String>] = [:]
    var macros: Swift::Set<Swift::String> = []
    let manifests = onDisk ? packageTargetImportEdgeDependencyManifests(root: root, manifest: manifest).paths : []
    for path in manifests {
        guard let text = Lint.Rule.Scope.File.text(at: path) else { continue }
        let dependency = PackageTargetImportEdgeManifestVisitor(tree: Parser.parse(source: text)).manifest
        for (product, targets) in dependency.products { members[product, default: []].formUnion(targets) }
        for target in dependency.targets where target.kind == .macro {
            macros.insert(packageTargetImportEdgeNormalize(target.name))
        }
    }

    var records: [Diagnostic.Record] = []
    for target in manifest.targets {
        var imported: Swift::Set<Swift::String> = []
        if onDisk {
            let directory =
                target.explicitPath.map { root + "/" + $0 }
                ?? root + "/" + (target.kind == .testTarget ? "Tests/" : "Sources/") + target.name
            guard Lint.Rule.Scope.File.isDirectory(directory), let folder = try? File.Directory(validating: directory) else {
                continue
            }
            for path in Lint.Rule.Scope.File.sources(under: folder) {
                guard let text = Lint.Rule.Scope.File.text(at: path) else { continue }
                let tree = Parser.parse(source: text)
                let converter = SourceLocationConverter(fileName: path, tree: tree)
                imported.formUnion(PackageTargetImportEdgeImportVisitor(tree: tree, converter: converter).imports.keys)
            }
        } else {
            let base = (target.kind == .testTarget ? "Tests/" : "Sources/") + target.name + "/"
            let paths = source.index.imports.keys.filter { $0.underlying.hasPrefix(base) }
            guard !paths.isEmpty else { continue }
            for path in paths { imported.formUnion((source.index.imports[path] ?? []).map(\.module)) }
        }
        var seen: Swift::Set<Swift::String> = []
        for dependency in target.dependencies {
            let name: Swift::String
            switch dependency {
            case .product(let product): name = product
            case .byName(let product) where !manifest.targets.contains { $0.name == product }: name = product
            default: continue
            }
            guard seen.insert(name).inserted else { continue }
            let modules = members[name] ?? [packageTargetImportEdgeNormalize(name)]
            let expands = !modules.isDisjoint(with: macros) || (members[name] == nil && name.hasSuffix(" Macros"))
            guard !expands, modules.isDisjoint(with: imported) else { continue }
            let location = source.converter.location(for: target.position)
            records.append(
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "unimported product",
                    message: "[unimported product]: target `\(target.name)` lists the product `\(name)`, and no source "
                        + "file of the target imports a module of it. Remove the entry; a product that only a macro "
                        + "expansion needs is not a finding."
                )
            )
        }
    }
    return records
}
