public import Cardinal

extension Rule.Inventory {
    public struct Row: Swift.Sendable, Swift.Equatable {
        public let repository: Rule.Repository.Slug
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
        public let baseline: Swift.String?
        public let ci: Swift.String?
        public let depth: Cardinal?
        public let vendor: Swift.String?
        public let clash: Swift.String?
        public let platform: Swift.Bool
        public let layer: Rule.Repository.Layer?

        public init(
            repository: Rule.Repository.Slug,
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
            baseline: Swift.String? = nil,
            ci: Swift.String? = nil,
            depth: Cardinal? = nil,
            vendor: Swift.String? = nil,
            clash: Swift.String? = nil,
            platform: Swift.Bool = false,
            layer: Rule.Repository.Layer? = nil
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
            self.baseline = baseline
            self.ci = ci
            self.depth = depth
            self.vendor = vendor
            self.clash = clash
            self.platform = platform
            self.layer = layer
        }
    }
}

extension Rule.Inventory.Row {
    public var published: Swift.Bool { visibility == "public" }
}
