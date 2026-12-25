#if Command
    import File_System
    public import Package_Manager
    public import Package_Manager_Model
    import Path
    public import Rule

    import struct Swift.String

    extension Rule.Repository.Policy {
        public struct Manifest: Sendable, Equatable {
            public let documents: [Document]
            public let resolved: String?
            public let graph: [Document]

            public init(documents: [Document], resolved: String?, graph: [Document] = []) {
                self.documents = documents.sorted { $0.name < $1.name }
                self.resolved = resolved
                self.graph = graph.sorted { $0.name < $1.name }
            }
        }
    }

    extension Rule.Repository.Policy.Manifest {
    }

    extension Rule.Repository.Policy.Manifest {
        public var dependencies: [Package.Manifest.Dependency.Repository] {
            documents.flatMap { document in
                Package.Manifest.Dependency.Repository.all(
                    in: document.source,
                    document: document.name
                )
            }
        }

        public func findings(
            identityOf repository: Rule::Rule.Repository.Slug
        ) throws(Package.Manifest.Identity.Conflict.Error) -> [Package.Manifest.Identity.Conflict.Finding] {
            guard !Self.identityExempt(repository: repository) else { return [] }
            var entries: [Package.Manifest.Identity.Conflict.Entry] = []
            for document in documents + graph {
                entries += Package.Manifest.Identity.Conflict.entries(
                    in: document.source,
                    document: document.name
                )
            }
            if let resolved {
                entries += try Package.Manifest.Identity.Conflict.entries(inResolved: resolved)
            }
            return Package.Manifest.Identity.Conflict.findings(in: entries)
        }

        static func identityExempt(repository: Rule::Rule.Repository.Slug) -> Swift.Bool {
            repository.description.split(separator: "/").last == "swift-html-prism"
        }
    }

    extension Rule.Repository.Policy.Manifest {
        public static func read(at root: Swift.String) throws(Error) -> Self {
            let top: File.Directory
            do { top = try File.Directory(validating: root) } catch { throw .unreadableRoot(root) }
            guard let documents = Self.documents(in: top, named: "") else {
                throw .unreadableRoot(root)
            }
            var graph: [Document] = []
            var visited: Swift.Set<Swift.String> = [""]
            var pending = Self.paths(in: documents, from: [])
            if let checkouts = Self.directory(".build/checkouts", below: top) {
                for name in (Rule.Repository.Policy.names(at: checkouts) ?? []).sorted() {
                    guard let checkout = Self.directory(".build/checkouts/" + name, below: top),
                        Rule.Repository.Policy.isDirectory(at: checkout.path)
                    else { continue }
                    pending.append(".build/checkouts/" + name)
                }
            }
            while let next = pending.first {
                pending.removeFirst()
                guard visited.insert(next).inserted, visited.count < 4096,
                    let below = Self.directory(next, below: top),
                    let found = Self.documents(in: below, named: next + "/")
                else { continue }
                graph += found
                if !next.hasPrefix(".build/") {
                    pending += Self.paths(in: found, from: next.split(separator: "/").map(Swift.String.init))
                }
            }
            let pins = top.path / File.Path.Component(unchecked: "Package.resolved")
            return Self(documents: documents, resolved: Rule.Repository.Policy.text(at: pins), graph: graph)
        }

        private static func directory(_ relative: Swift.String, below top: File.Directory) -> File.Directory? {
            do { return try File.Directory(validating: Swift.String(top.path) + "/" + relative) } catch { return nil }
        }

        private static func documents(in directory: File.Directory, named prefix: Swift.String) -> [Document]? {
            guard let names = Rule.Repository.Policy.names(at: directory) else { return nil }
            return names.filter(Package.Manifest.Identity.Conflict.isRootManifest).sorted()
                .compactMap { name -> Document? in
                    Rule.Repository.Policy.text(at: directory.path / File.Path.Component(unchecked: name))
                        .map { Document(name: prefix + name, source: $0) }
                }
        }

        private static func paths(in documents: [Document], from components: [Swift.String]) -> [Swift.String] {
            var paths: [Swift.String] = []
            for document in documents {
                let code = Package.Manifest.Source.code(in: document.source)
                for clause in Package.Manifest.Clause.all(in: code) {
                    guard let path = clause.declared.path?.string, !path.hasPrefix("/") else { continue }
                    paths.append(Self.joined(components, path.split(separator: "/").map(Swift.String.init)))
                }
            }
            return paths
        }

        private static func joined(_ base: [Swift.String], _ steps: [Swift.String]) -> Swift.String {
            var components = base
            for component in steps {
                switch component {
                case ".": continue

                case "..":
                    if let last = components.last, last != ".." { components.removeLast() } else { components.append("..") }

                default: components.append(component)
                }
            }
            return components.joined(separator: "/")
        }
    }
#endif
