#if Command
    public import Package_Manager
    public import Package_Manager_Model
    import Path
    public import Rule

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
            guard let documents = Self.documents(in: root, named: "") else {
                throw .unreadableRoot(root)
            }
            var graph: [Document] = []
            var visited: Swift.Set<Swift.String> = [""]
            var pending = Self.paths(in: documents, from: "")
            let checkouts = root + "/.build/checkouts"
            for name in (Rule.Repository.Policy.names(at: checkouts) ?? []).sorted()
            where Rule.Repository.Policy.isDirectory(at: checkouts + "/" + name) {
                pending.append(".build/checkouts/" + name)
            }
            while let directory = pending.first {
                pending.removeFirst()
                guard visited.insert(directory).inserted, visited.count < 4096,
                    let found = Self.documents(in: root + "/" + directory, named: directory + "/")
                else { continue }
                graph += found
                if !directory.hasPrefix(".build/") { pending += Self.paths(in: found, from: directory) }
            }
            return Self(
                documents: documents,
                resolved: Rule.Repository.Policy.text(at: root + "/Package.resolved"),
                graph: graph
            )
        }

        private static func documents(in directory: Swift.String, named prefix: Swift.String) -> [Document]? {
            guard let names = Rule.Repository.Policy.names(at: directory) else { return nil }
            return names.filter(Package.Manifest.Identity.Conflict.isRootManifest).sorted()
                .compactMap { name -> Document? in
                    Rule.Repository.Policy.text(at: directory + "/" + name)
                        .map { Document(name: prefix + name, source: $0) }
                }
        }

        private static func paths(in documents: [Document], from directory: Swift.String) -> [Swift.String] {
            var paths: [Swift.String] = []
            for document in documents {
                let code = Package.Manifest.Source.code(in: document.source)
                for clause in Package.Manifest.Clause.all(in: code) {
                    guard let path = clause.declared.path?.string, !path.hasPrefix("/") else { continue }
                    paths.append(Self.joined(directory, path))
                }
            }
            return paths
        }

        private static func joined(_ directory: Swift.String, _ relative: Swift.String) -> Swift.String {
            var components = directory.split(separator: "/").map(Swift.String.init)
            for component in relative.split(separator: "/").map(Swift.String.init) {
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
