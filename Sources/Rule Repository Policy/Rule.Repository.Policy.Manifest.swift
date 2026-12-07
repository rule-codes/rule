public import GitHub
public import Package_Manager
public import Rule_Model

extension Rule.Repository.Policy {
    /// The root manifest documents of one package checkout: every
    /// `Package.swift` variant beside the checkout root, and the root
    /// `Package.resolved` when there is one. The dependency and identity
    /// policies read their facts from this value, not from the disk.
    public struct Manifest: Sendable, Equatable {
        /// Root manifests, sorted by document name.
        public let documents: [Document]
        /// The root `Package.resolved` text, or `nil` when absent or unreadable.
        public let resolved: String?
        /// The manifests of the rest of the package's graph: its path dependencies, followed, and every resolved
        /// checkout under `.build/checkouts`, each named by its path relative to the root, sorted.
        public let graph: [Document]

        public init(documents: [Document], resolved: String?, graph: [Document] = []) {
            self.documents = documents.sorted { $0.name < $1.name }
            self.resolved = resolved
            self.graph = graph.sorted { $0.name < $1.name }
        }
    }
}

extension Rule.Repository.Policy.Manifest {
    public struct Document: Sendable, Equatable {
        public let name: String
        public let source: String

        public init(name: String, source: String) {
            self.name = name
            self.source = source
        }
    }
}

extension Rule.Repository.Policy.Manifest {
    /// Source-control dependency facts across every root manifest, in
    /// document order.
    public var dependencies: [Package.Manifest.Dependency.Repository] {
        documents.flatMap { document in
            Package.Manifest.Dependency.Repository.all(
                in: document.source,
                document: document.name
            )
        }
    }

    /// Package identities with distinct canonical locations across the
    /// root manifests, the manifests of the package's graph and
    /// `Package.resolved`. Repositories exempt from the
    /// identity rule have none. A `Package.resolved` that is not a resolved
    /// file throws rather than passing as having no pins.
    public func identityFindings(
        repository: GitHub::GitHub.Repository.Slug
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

    /// Whether `repository` (`owner/name`) is outside the identity rule.
    /// swift-html-prism is the one exemption.
    static func identityExempt(repository: GitHub::GitHub.Repository.Slug) -> Swift.Bool {
        repository.description.split(separator: "/").last == "swift-html-prism"
    }
}

extension Rule.Repository.Policy.Manifest {
    /// Reads the root manifests at `root`, and the manifests of the package's graph: its path dependencies, followed
    /// through their own manifests, and every checkout under `.build/checkouts`. An unreadable root is a refusal; a
    /// manifest that is listed but unreadable contributes nothing, as does a missing `Package.resolved`.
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

    /// The root manifests in `directory`, each named `prefix` and its file name, or `nil` when the directory cannot
    /// be listed.
    private static func documents(in directory: Swift.String, named prefix: Swift.String) -> [Document]? {
        guard let names = Rule.Repository.Policy.names(at: directory) else { return nil }
        return names.filter(Package.Manifest.Identity.Conflict.isRootManifest).sorted()
            .compactMap { name -> Document? in
                Rule.Repository.Policy.text(at: directory + "/" + name)
                    .map { Document(name: prefix + name, source: $0) }
            }
    }

    /// The directories `documents`' path dependencies name, relative to the root, from a package at `directory`.
    private static func paths(in documents: [Document], from directory: Swift.String) -> [Swift.String] {
        var paths: [Swift.String] = []
        for document in documents {
            let code = Package.Manifest.Source.code(in: document.source)
            for clause in Package.Manifest.Clause.all(in: code) {
                guard let path = clause.declared.path, !path.hasPrefix("/") else { continue }
                paths.append(Self.joined(directory, path))
            }
        }
        return paths
    }

    /// `relative` resolved against `directory`, both relative to the root, with `.` and `..` folded.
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
