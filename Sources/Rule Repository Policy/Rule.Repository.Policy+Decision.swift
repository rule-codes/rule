public import Rule

extension Rule.Repository.Policy {
    public struct Repository: Codable, Equatable, Sendable {
        public let id: Int64
        public let name: String
        public let fullName: String
        public let visibility: String
        public let archived: Bool
        public let disabled: Bool
        public let fork: Bool
        public let size: Int

        public init(
            id: Int64,
            name: String,
            fullName: String,
            visibility: String,
            archived: Bool,
            disabled: Bool,
            fork: Bool,
            size: Int
        ) {
            self.id = id
            self.name = name
            self.fullName = fullName
            self.visibility = visibility
            self.archived = archived
            self.disabled = disabled
            self.fork = fork
            self.size = size
        }
    }

    internal static func staticExclusion(
        of repository: Repository
    ) -> Exclusion? {
        guard repository.owner != "tenthijeboonkkamp" else {
            return .deniedOwner
        }
        guard repository.visibility == "public" else {
            return .notPublic
        }
        guard !repository.archived else { return .archived }
        guard !repository.disabled else { return .disabled }
        guard !repository.fork else { return .fork }
        guard repository.size > 0 else { return .empty }
        return nil
    }

    public static func decision(
        for repository: Repository,
        manifestKind: String?,
        vulnerabilityReporting: Reporting?
    ) -> Decision {
        if let exclusion = staticExclusion(of: repository) {
            return .excluded(exclusion)
        }
        guard let manifestKind else {
            return .excluded(.missingRootManifest)
        }
        guard manifestKind == "file" else {
            return .excluded(.rootManifestNotFile)
        }
        switch vulnerabilityReporting {
        case .enabled:
            return .converged

        case .disabled:
            return .enable

        case nil:
            return .excluded(.missingRootManifest)
        }
    }
}

extension Rule.Repository.Policy.Repository {
    public var owner: String {
        String(fullName.prefix { $0 != "/" })
    }
}
