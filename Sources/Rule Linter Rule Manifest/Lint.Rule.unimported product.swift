#if Command
    internal import File_System
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule
    internal import Rule_Definitions
    internal import SwiftParser
    internal import SwiftSyntax
    internal import Package

    extension Lint.Rule {
        public static let `unimported product` = Lint.Rule(.`unimported product`) { source in
            unimportedProductSites(source: source)
        }
    }

    internal func unimportedProductSites(source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {
        let runPath = Swift::String(describing: source.path)
        guard runPath == "Package.swift" || runPath.hasSuffix("/Package.swift") else { return [] }
        let filePath = source.file.name.id
        let root = filePath.hasSuffix("/Package.swift") ? Swift::String(filePath.dropLast("/Package.swift".count)) : ""
        let onDisk = !root.isEmpty && Lint.Rule.Scope.File.isDirectory(root)

        let manifest = PackageTargetImportEdgeManifestVisitor(tree: source.tree).manifest
        var members: [Swift::String: Swift::Set<Swift::String>] = [:]
        var macros: Swift::Set<Swift::String> = []
        var packages: [Swift::String: (root: Swift::String, targets: [Manifest.Target])] = [:]
        let manifests = onDisk ? packageTargetImportEdgeDependencyManifests(root: root, manifest: manifest).paths : []
        for path in manifests {
            guard let text = Lint.Rule.Scope.File.text(at: path) else { continue }
            let dependency = PackageTargetImportEdgeManifestVisitor(tree: Parser.parse(source: text)).manifest
            for (product, targets) in dependency.products { members[product, default: []].formUnion(targets) }
            let package = (root: Swift::String(path.dropLast("/Package.swift".count)), targets: dependency.targets)
            for target in dependency.targets { packages[Package::Package.Module(of: target.name).name] = package }
            for target in dependency.targets where target.kind == .macro {
                macros.insert(Package::Package.Module(of: target.name).name)
            }
        }

        var sites: [Lint.Rule.Site] = []
        for target in manifest.targets {
            var imported: Swift::Set<Swift::String> = []
            var texts: [Swift::String] = []
            if onDisk {
                let directory =
                    target.explicitPath.map { root + "/" + $0.portable }
                    ?? root + "/" + (target.kind == .testTarget ? "Tests/" : "Sources/") + target.name
                guard Lint.Rule.Scope.File.isDirectory(directory), let folder = try? File.Directory(validating: directory) else {
                    continue
                }
                let files = Lint.Rule.Scope.File.sources(under: folder)
                guard !files.isEmpty else { continue }
                for path in files {
                    guard let text = Lint.Rule.Scope.File.text(at: path) else { continue }
                    texts.append(text)
                    let tree = Parser.parse(source: text)
                    let converter = SourceLocationConverter(fileName: path, tree: tree)
                    imported.formUnion(PackageTargetImportEdgeImportVisitor(tree: tree, converter: converter).imports.keys)
                }
            } else {
                let base = (target.kind == .testTarget ? "Tests/" : "Sources/") + target.name + "/"
                let paths = source.index.imports.keys.filter { $0.portable.hasPrefix(base) }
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
                let modules = members[name] ?? [Package::Package.Module(of: name).name]
                let expands = !modules.isDisjoint(with: macros) || (members[name] == nil && (name.hasSuffix(" Macros") || name.hasSuffix(" Macro")))
                guard !expands, modules.isDisjoint(with: imported) else { continue }
                guard !texts.contains(where: { unimportedProductNamesLibrary(.init(_unchecked: name), in: $0) }) else { continue }
                let foundByName = modules.contains { module in
                    packages[module].map { unimportedProductFindsByName(module, root: $0.root, targets: $0.targets) } ?? false
                }
                guard !foundByName else { continue }
                sites.append(
                    Lint.Rule.Site(
                        at: target.position,
                        case: "unimported",
                        ["target": target.name, "product": name]
                    )
                )
            }
        }
        return sites
    }

    private func unimportedProductNamesLibrary(_ product: Package::Package.Product.Name, in text: Swift::String) -> Swift::Bool {
        ["lib\(product).dylib", "lib\(product).so", "\(product).dll"].contains { text.contains($0) }
    }

    private func unimportedProductFindsByName(
        _ module: Swift::String,
        root: Swift::String,
        targets: [Manifest.Target]
    ) -> Swift::Bool {
        let mangled = "\"$s\(module.utf8.count)\(module)"
        for target in targets where target.kind != .testTarget {
            let directory = root + "/" + (target.explicitPath?.portable ?? "Sources/" + target.name)
            guard Lint.Rule.Scope.File.isDirectory(directory) else { continue }
            let folder: File.Directory
            do { folder = try File.Directory(validating: directory) } catch { continue }
            let own = Package::Package.Module(of: target.name).name == module
            for path in Lint.Rule.Scope.File.sources(under: folder) {
                guard let text = Lint.Rule.Scope.File.text(at: path) else { continue }
                if text.contains(mangled) { return true }
                guard own, text.contains("@c") || text.contains("@_cdecl") else { continue }
                let attributes = Lint.Syntax.collect(AttributeSyntax.self, in: Parser.parse(source: text))
                if attributes.contains(where: { ["c", "_cdecl"].contains($0.attributeName.trimmedDescription) }) { return true }
            }
        }
        return false
    }
#endif
