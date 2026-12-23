#if Command
    internal import Lint
    package import Package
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
            name.map { Manifest.concept(of: Package.Name(_unchecked: $0)) }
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
#endif
