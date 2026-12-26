#if Command
    package import Path
    internal import File_System
    package import Lint
    package import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftParser
    internal import Synchronization

    package struct ManifestPackageSources: Sendable {
        package let graph: Manifest.Graph
        package let files: [Swift::String: [Swift::String]]
        package let facts: [Swift::String: Manifest.Facts]
        private let owners: [Swift::String: Swift::String]
        package let paths: [Swift::String]

        private init(graph: Manifest.Graph, files: [Swift::String: [Swift::String]], facts: [Swift::String: Manifest.Facts]) {
            self.graph = graph
            self.facts = facts
            var owners: [Swift::String: Swift::String] = [:]
            for target in graph.targets.sorted(by: { ($0.directory?.path.count ?? 0) < ($1.directory?.path.count ?? 0) }) {
                for file in files[target.name] ?? [] { owners[file] = target.name }
            }
            self.owners = owners
            self.paths = owners.keys.sorted()
            var owned: [Swift::String: [Swift::String]] = [:]
            for file in paths {
                if let owner = owners[file] { owned[owner, default: []].append(file) }
            }
            self.files = owned
        }
    }

    extension ManifestPackageSources {
        // SAFETY: guards a per-root manifest sources cache shared by synchronous lint rule checks running in parallel.
        private static let cache = Mutex<[Swift::String: ManifestPackageSources]>([:])

        package static func of(_ source: borrowing Lint.Source.Parsed) -> Self? {
            if let root = Lint.Rule.Scope.File.root(of: source) { return of(root: root) }
            let file = Swift::String(source.file.name.id.map { $0 == "\\" ? "/" : $0 })
            let relative = relative(source)
            guard file.hasPrefix("./"), !relative.isEmpty, file.hasSuffix("/" + relative) else { return nil }
            let root = Swift::String(file.dropLast(relative.count + 1))
            guard Lint.Rule.Scope.File.isFile(root + "/Package.swift") else { return nil }
            return of(root: root)
        }

        package static func of(root: Swift::String) -> Self? {
            if let hit = cache.withLock({ $0[root] }) { return hit }
            guard let text = Lint.Rule.Scope.File.text(at: root + "/Package.swift") else { return nil }
            let graph = Manifest.Graph(tree: Parser.parse(source: text))
            var files: [Swift::String: [Swift::String]] = [:]
            var facts: [Swift::String: Manifest.Facts] = [:]
            for target in graph.targets where target.kind != .test && target.kind != .other {
                let directory: File.Directory
                guard let folder = target.directory?.path.portable else { continue }
                do { directory = try File.Directory(validating: root + "/" + folder) } catch { continue }
                let paths = Lint.Rule.Scope.File.sources(under: directory).map { path in
                    Swift::String(Swift::String(path.map { $0 == "\\" ? "/" : $0 }).dropFirst(root.count + 1))
                }
                files[target.name] = paths
                for path in paths where facts[path] == nil {
                    guard let text = Lint.Rule.Scope.File.text(at: root + "/" + path) else { continue }
                    facts[path] = Manifest.Facts(tree: Parser.parse(source: text))
                }
            }
            let sources = Self(graph: graph, files: files, facts: facts)
            cache.withLock { $0[root] = sources }
            return sources
        }

        package static func graph(root: Swift::String) -> Manifest.Graph? {
            if let hit = cache.withLock({ $0[root] }) { return hit.graph }
            return Lint.Rule.Scope.File.text(at: root + "/Package.swift").map { Manifest.Graph(tree: Parser.parse(source: $0)) }
        }

        package static func relative(_ source: borrowing Lint.Source.Parsed) -> Swift::String {
            source.path.portable.split(separator: "/", omittingEmptySubsequences: true).filter { $0 != "." }
                .joined(separator: "/")
        }

        package func target(containing path: Path::Path?) -> Manifest.Graph.Target? {
            path.flatMap { owners[$0.portable] }.flatMap(graph.target(named:))
        }
    }
#endif
