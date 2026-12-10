extension Rule.Inventory {
    public struct Row: Swift.Sendable, Swift.Equatable {
        public let repository: Swift.String
        public let owner: Swift.String
        public let visibility: Swift.String
        public let archived: Swift.Bool
        public let kind: Swift.String?
        public let description: Swift.String?
        public let readme: Swift.String?
        public let platforms: [Swift.String]
        public let embeddedTarget: Swift.String?
        public let upstream: Swift.String?
        public let matches: Swift.String?
        public let ci: Swift.String?
        public let depth: Swift.Int?

        public init(
            repository: Swift.String,
            owner: Swift.String = "",
            visibility: Swift.String = "public",
            archived: Swift.Bool = false,
            kind: Swift.String? = nil,
            description: Swift.String? = nil,
            readme: Swift.String? = nil,
            platforms: [Swift.String] = [],
            embeddedTarget: Swift.String? = nil,
            upstream: Swift.String? = nil,
            matches: Swift.String? = nil,
            ci: Swift.String? = nil,
            depth: Swift.Int? = nil
        ) {
            self.repository = repository
            self.owner = owner
            self.visibility = visibility
            self.archived = archived
            self.kind = kind
            self.description = description
            self.readme = readme
            self.platforms = platforms
            self.embeddedTarget = embeddedTarget
            self.upstream = upstream
            self.matches = matches
            self.ci = ci
            self.depth = depth
        }
    }
}

extension Rule.Inventory.Row {
    public var published: Swift.Bool { visibility == "public" }
}
