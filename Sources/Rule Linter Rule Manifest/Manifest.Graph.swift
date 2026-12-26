#if Command
    internal import File_System
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    package import Package
    package import Path
    package import Rule_Manifest
    internal import SwiftParser
    internal import SwiftSyntax
    internal import Lint_Rule_Package

    extension Manifest.Graph {
        package var concept: Package.Concept? {
            guard let name else { return nil }
            let concepts = Manifest.concepts(of: Package.Name(_unchecked: name))
            return concepts.first { concept in
                targets.contains { $0.kind == .regular && Package.Concept(type: [$0.name]) == concept }
            } ?? concepts.last
        }
    }

    extension Manifest.Graph {
        package func target(at file: Path::Path, of kind: Manifest.Graph.Kind? = nil) -> Target? {
            targets.filter { kind == nil || $0.kind == kind }.compactMap { target in target.directory.map { (target: target, directory: $0.path.portable) } }
                .filter { file.portable.hasPrefix($0.directory + "/") }.max { $0.directory.count < $1.directory.count }?.target
        }

        package var primaryTarget: Target? {
            guard let concept else { return nil }
            return targets.first { $0.kind == .regular && Package.Concept(type: [$0.name]) == concept }
        }

        internal var primaryProduct: Product? {
            guard let concept else { return nil }
            return products.first { Package.Concept(type: [$0.name]) == concept }
        }
    }

    extension Manifest.Graph {
        package func support(giving product: Package::Package.Product.Name, of package: Swift::String, root: Swift::String) -> Swift::String? {
            let named = dependencies.first { package.lowercased() == $0.identity || package.lowercased() == $0.name }
            guard let named, let checkout = manifestCheckout(of: named, root: root),
                let upstream = ManifestPackageSources.graph(root: checkout),
                let asked = upstream.products.first(where: { $0.name == product.underlying }), !asked.targets.isEmpty
            else { return nil }
            let modules = Swift::Set(asked.targets.map { Package::Package.Module(of: $0).name })
            return upstream.products.first {
                manifestIsTestSupport($0.name) && modules.isSubset(of: upstream.given(by: $0.targets, checkout: checkout))
            }?.name
        }

        private func given(by members: [Swift::String], checkout: Swift::String) -> Swift::Set<Swift::String> {
            let owners = Swift::Dictionary(targets.map { (Package::Package.Module(of: $0.name).name, $0) }) { first, _ in first }
            var given: Swift::Set<Swift::String> = []
            var stack = members.map { Package::Package.Module(of: $0).name }
            while let module = stack.popLast() {
                guard given.insert(module).inserted, let folder = owners[module]?.directory?.path.portable else { continue }
                let directory: File.Directory
                do { directory = try File.Directory(validating: checkout + "/" + folder) } catch { continue }
                for path in Lint.Rule.Scope.File.sources(under: directory) {
                    let file = Swift::String(path.map { $0 == "\\" ? "/" : $0 })
                    guard let text = Lint.Rule.Scope.File.text(at: file) else { continue }
                    stack += Lint.Syntax.collect(ImportDeclSyntax.self, in: Parser.parse(source: text)).filter { node in
                        node.importKindSpecifier == nil
                            && node.attributes.contains {
                                $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "_exported"
                            }
                    }.compactMap { $0.path.first?.name.text }
                }
            }
            return given
        }
    }
#endif
