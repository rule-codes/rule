#if Command
    internal import File_System
    internal import Path
    package import Lint
    package import Lint_Place
    internal import Lint_Rule_Scope

    extension Manifest {
        package struct Test: Sendable {
            package let target: Swift::String
            package let base: Swift::String
            package let folders: [Swift::String]
            package let stem: Swift::String
            package let sources: [Source]?
        }
    }

    extension Manifest.Test {
        package init?(_ source: borrowing Lint.Source.Parsed) {
            if Manifest.isUpstream(source.index.license) { return nil }
            let path = ManifestPackageSources.relative(source)
            let components = path.split(separator: "/").map(Swift::String.init)
            guard let file = components.last, file.hasSuffix(".swift"), file != "Package.swift",
                !components.contains("Fixtures"), !components.contains(where: { $0.hasPrefix(".") })
            else { return nil }
            let graph = Lint.Rule.Scope.File.root(of: source).flatMap(ManifestPackageSources.graph(root:))
            let owner = Path::Path(checking: path).flatMap { graph?.target(at: $0, of: .test) }
            if let owner, let directory = owner.directory {
                self.target = owner.name
                self.base = directory.path.portable
            } else {
                guard components.count > 2, components[0] == "Tests",
                    components[1].hasSuffix(" Tests") || components[1].hasSuffix(" Journeys")
                else { return nil }
                self.target = components[1]
                self.base = "Tests/" + components[1]
            }
            self.folders = path.dropFirst(base.count + 1).split(separator: "/").dropLast().map(Swift::String.init)
            self.stem = Self.plain(Swift::String(file.dropLast(".swift".count)))
            self.sources = Self.sources(of: target, in: graph, among: source.index.imports.keys.map(\.portable))
        }

        package var live: Swift::Bool { target.hasSuffix(" Live Tests") }

        package var front: Swift::Bool { live || target.hasSuffix(" Journeys") }

        package var subject: Swift::String? {
            stem.hasSuffix(" Tests") ? Swift::String(stem.dropLast(" Tests".count)) : nil
        }

        package static func plain(_ name: Swift::String) -> Swift::String {
            name.filter { $0 != "`" }
        }

        private static func sources(
            of target: Swift::String,
            in graph: Manifest.Graph?,
            among paths: [Swift::String]
        ) -> [Source]? {
            func files(in base: Swift::String) -> [Source] {
                paths.sorted().filter { $0.hasPrefix(base + "/") && $0.hasSuffix(".swift") }.map { path in
                    let components = path.dropFirst(base.count + 1).split(separator: "/").map(Swift::String.init)
                    return Source(
                        folders: Swift::Array(components.dropLast()),
                        stem: plain(Swift::String((components.last ?? "").dropLast(".swift".count)))
                    )
                }
            }
            let front = target.hasSuffix(" Live Tests") || target.hasSuffix(" Journeys")
            let library = target.hasSuffix(" Tests") ? Swift::String(target.dropLast(" Tests".count)) : target
            guard let graph else {
                let found = files(in: front ? "Sources" : "Sources/" + library)
                return found.isEmpty ? nil : found
            }
            let shipped = graph.targets.filter { $0.kind != .test && $0.kind != .other }
            let owners: [Manifest.Graph.Target]
            if front {
                owners = shipped
            } else if let owner = shipped.first(where: { $0.name == library }) {
                owners = [owner]
            } else {
                let edges = graph.target(named: target)?.edges.map(\.reference) ?? []
                owners = shipped.filter { edges.contains(.target($0.name)) }
            }
            let found = owners.compactMap(\.directory).flatMap { files(in: $0.path.portable) }
            return found.isEmpty ? nil : found
        }
    }
#endif
