extension Rule.Inventory {
    /// One repository as census places it. A key the document leaves out is `nil`, or empty for `platforms`.
    public struct Row: Swift.Sendable, Swift.Equatable {
        /// `owner/name`.
        public let repository: Swift.String
        public let owner: Swift.String
        /// `public` for every row rule.codes serves.
        public let visibility: Swift.String
        public let archived: Swift.Bool
        /// The repository's class (`atom`, `standard`, `composition`, `extensions`, `control`, `fork`, `product`,
        /// `host`, `house`, `film` …), or `nil` when census gives none.
        public let kind: Swift.String?
        /// The README family letter, such as `E`.
        public let readme: Swift.String?
        /// The platforms the repository is built for, such as `apple` and `linux`; empty is every platform.
        public let platforms: [Swift.String]
        /// The target an Embedded build builds.
        public let embeddedTarget: Swift.String?
        /// The address of the repository a fork follows.
        public let upstream: Swift.String?
        /// The upstream version a fork matches.
        public let matches: Swift.String?
        /// How CI runs the repository: `per-issue` for reproducers its own workflow runs one by one.
        public let ci: Swift.String?
        public let depth: Swift.Int?

        public init(
            repository: Swift.String,
            owner: Swift.String = "",
            visibility: Swift.String = "public",
            archived: Swift.Bool = false,
            kind: Swift.String? = nil,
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
    /// Whether the repository is public: its row states `visibility: public`.
    public var published: Swift.Bool { visibility == "public" }
}
