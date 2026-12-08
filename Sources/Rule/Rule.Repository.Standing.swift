extension Rule.Repository {
    /// What a lint knows of the repository it lints: its class and whether it is public. The lint reads both from
    /// rule.codes' inventory, or takes the class from `--class` for a repository the inventory does not hold, and
    /// hands them to its runner through ``environment``.
    public struct Standing: Swift.Sendable, Swift.Equatable {
        /// The class as census states it; empty when it states none.
        public let kind: Swift.String
        public let published: Swift.Bool

        public init(kind: Swift.String = "", published: Swift.Bool = true) {
            self.kind = kind
            self.published = published
        }
    }
}

extension Rule.Repository.Standing {
    /// The variable that carries the class to the runner.
    public static let kindVariable: Swift.String = "RULE_CLASS"
    /// The variable that carries `public` or `private` to the runner.
    public static let visibilityVariable: Swift.String = "RULE_VISIBILITY"

    /// The standing of a repository whose inventory row is `row`: its class and its visibility from the row. A
    /// repository with no row is not public, and its class is `stated`.
    public init(_ row: Rule.Inventory.Row?, stated: Swift.String = "") {
        guard let row else {
            self.init(kind: stated, published: false)
            return
        }
        self.init(kind: row.kind ?? "", published: row.published)
    }

    /// The standing as the runner reads it. A runner that is told no visibility lints as for a public repository,
    /// under every licence rule.
    public init(environment read: (Swift.String) -> Swift.String?) {
        self.init(
            kind: read(Self.kindVariable) ?? "",
            published: read(Self.visibilityVariable) != "private"
        )
    }

    /// The variables the runner reads the standing from.
    public var environment: [Swift.String: Swift.String] {
        [Self.kindVariable: kind, Self.visibilityVariable: published ? "public" : "private"]
    }
}
