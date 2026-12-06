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
