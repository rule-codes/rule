extension Rule.Repository {
    public struct Standing: Swift.Sendable, Swift.Equatable {
        public let kind: Swift.String
        public let published: Swift.Bool
        public let defaults: Swift.Set<Swift.String>?

        public init(kind: Swift.String = "", published: Swift.Bool = true, defaults: Swift.Set<Swift.String>? = nil) {
            self.kind = kind
            self.published = published
            self.defaults = defaults
        }
    }
}

extension Rule.Repository.Standing {
    internal static let kindVariable: Swift.String = "RULE_CLASS"
    internal static let visibilityVariable: Swift.String = "RULE_VISIBILITY"
    internal static let defaultsVariable: Swift.String = "RULE_UPSTREAM_DEFAULT_TRAITS"

    public var fork: Swift.Bool { kind == "fork" }

    public init(_ row: Rule.Inventory.Row?, stated: Swift.String = "") {
        guard let row else {
            self.init(kind: stated, published: false)
            return
        }
        self.init(kind: row.kind ?? "", published: row.published)
    }

    public init(environment read: (Swift.String) -> Swift.String?) {
        self.init(
            kind: read(Self.kindVariable) ?? "",
            published: read(Self.visibilityVariable) != "private",
            defaults: read(Self.defaultsVariable).map { listed in
                Swift.Set(listed.split(separator: ",").map(Swift.String.init))
            }
        )
    }

    public func with(defaults: Swift.Set<Swift.String>?) -> Self {
        Self(kind: kind, published: published, defaults: defaults)
    }

    public var environment: [Swift.String: Swift.String] {
        var variables = [Self.kindVariable: kind, Self.visibilityVariable: published ? "public" : "private"]
        if let defaults { variables[Self.defaultsVariable] = defaults.sorted().joined(separator: ",") }
        return variables
    }
}
