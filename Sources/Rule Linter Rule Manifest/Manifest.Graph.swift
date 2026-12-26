#if Command
    internal import File_System
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    package import Package
    package import Path
    internal import SwiftParser
    package import SwiftSyntax

    extension Manifest {
        package struct Graph: Sendable {
            package var name: Swift::String?
            package var position: AbsolutePosition?
            package var products: [Product] = []
            package var executables: [Product] = []
            package var targets: [Target] = []
            package var traits: [Swift::String] = []
            package var defaults: [Swift::String] = []
            package var enabled: [Swift::String: [Swift::String]] = [:]
            package var dependencies: [Dependency] = []
            package var pluginPackages: Swift::Set<Swift::String> = []
            var unhandledSourceShape: Swift::String?

            package init() {}
        }
    }

    extension Manifest.Graph {
        package init(tree: SourceFileSyntax) {
            let visitor = ManifestGraphVisitor(accessorsOf: tree)
            visitor.read(tree)
            self = visitor.graph
            self.unhandledSourceShape = visitor.unhandledSourceShape
            let names = Swift::Set(targets.map(\.name))
            for index in targets.indices {
                for edge in targets[index].edges.indices {
                    guard case .target(let name) = targets[index].edges[edge].reference, !names.contains(name) else { continue }
                    targets[index].edges[edge].reference = .product(name, package: name)
                }
            }
        }

        package var concept: Package.Concept? {
            guard let name else { return nil }
            let concepts = Manifest.concepts(of: Package.Name(_unchecked: name))
            return concepts.first { concept in
                targets.contains { $0.kind == .regular && Package.Concept(type: [$0.name]) == concept }
            } ?? concepts.last
        }

        package var defaultTraits: Swift::Set<Swift::String> {
            var on: Swift::Set<Swift::String> = []
            var stack = defaults
            while let name = stack.popLast() {
                guard on.insert(name).inserted else { continue }
                stack += enabled[name] ?? []
            }
            return on
        }

        package func target(named name: Swift::String) -> Target? {
            targets.first { $0.name == name }
        }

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

        package func closure(of target: Swift::String) -> Swift::Set<Swift::String> {
            var seen: Swift::Set<Swift::String> = []
            var stack = [target]
            while let name = stack.popLast() {
                guard seen.insert(name).inserted, let target = self.target(named: name) else { continue }
                for edge in target.edges where !edge.gated {
                    if case .target(let next) = edge.reference { stack.append(next) }
                }
            }
            return seen
        }

        package func packages(reachedBy targets: Swift::Set<Swift::String>) -> Swift::Set<Swift::String> {
            var packages: Swift::Set<Swift::String> = []
            for name in targets {
                for edge in self.target(named: name)?.edges ?? [] where !edge.gated {
                    if case .product(_, let package) = edge.reference { packages.insert(package) }
                }
            }
            return packages
        }

        package func macros(implementedBy name: Swift::String) -> [Swift::String] {
            targets.filter { $0.kind == .macro && $0.edges.contains { $0.reference == .target(name) } }.map(\.name)
        }

        func macroGroup(of name: Swift::String) -> Swift::Set<Swift::String> {
            var group: Swift::Set<Swift::String> = [name]
            for macro in targets where macro.kind == .macro {
                var members: Swift::Set<Swift::String> = [macro.name]
                for edge in macro.edges {
                    if case .target(let target) = edge.reference { members.insert(target) }
                }
                for target in targets where target.kind != .test && target.edges.contains(where: { $0.reference == .target(macro.name) }) {
                    members.insert(target.name)
                }
                if members.contains(name) { group.formUnion(members) }
            }
            return group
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
