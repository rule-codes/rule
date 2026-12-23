extension Rule.Repository {
    public struct Standing: Swift.Sendable, Swift.Equatable {
        public let kind: Swift.String
        public let published: Swift.Bool
        public let defaults: Swift.Set<Swift.String>?
        public let platform: Swift.Bool
        public let layer: Rule.Repository.Layer?
        public let namespaces: Swift.Set<Swift.String>?
        public let neighbours: Swift.Set<Swift.String>
        public let upstream: Upstream?

        public init(
            kind: Swift.String = "",
            published: Swift.Bool = true,
            defaults: Swift.Set<Swift.String>? = nil,
            platform: Swift.Bool = false,
            layer: Rule.Repository.Layer? = nil,
            namespaces: Swift.Set<Swift.String>? = nil,
            neighbours: Swift.Set<Swift.String> = [],
            upstream: Upstream? = nil
        ) {
            self.kind = kind
            self.published = published
            self.defaults = defaults
            self.platform = platform
            self.layer = layer
            self.namespaces = namespaces
            self.neighbours = neighbours
            self.upstream = upstream
        }
    }
}

extension Rule.Repository.Standing {
    internal static let kindVariable: Swift.String = "RULE_STANDING_CLASS"
    internal static let visibilityVariable: Swift.String = "RULE_VISIBILITY"
    internal static let defaultsVariable: Swift.String = "RULE_UPSTREAM_DEFAULT_TRAITS"
    internal static let platformVariable: Swift.String = "RULE_PLATFORM"
    internal static let layerVariable: Swift.String = "RULE_LAYER"
    internal static let namespacesVariable: Swift.String = "RULE_NAMESPACES"
    internal static let neighboursVariable: Swift.String = "RULE_NEIGHBOURS"
    public static let kernelRole: Swift.String = "kernel"

    public var fork: Swift.Bool { kind == "fork" }

    public var product: Swift.Bool { kind == "product" }

    public init(
        _ row: Rule.Inventory.Row?,
        stated: Swift.String = "",
        roles: Rule.Roles = .init(),
        in inventory: Rule.Inventory? = nil
    ) {
        guard let row else {
            self.init(kind: stated, published: false)
            return
        }
        let kernel = roles.holder(of: Self.kernelRole).map {
            $0.description.lowercased() == row.repository.description.lowercased()
        }
        self.init(
            kind: row.kind ?? "",
            published: row.published,
            platform: row.platform || row.layer != nil || kernel == true,
            layer: row.layer ?? (kernel == true ? .kernel : nil),
            namespaces: inventory.map { $0.namespaces(of: row.repository.name) },
            neighbours: row.kind == Rule.Kind.standard.name ? inventory?.neighbours(of: row.repository.name) ?? [] : []
        )
    }

    public init(environment read: (Swift.String) -> Swift.String?) {
        self.init(
            kind: read(Self.kindVariable) ?? "",
            published: read(Self.visibilityVariable) != "private",
            defaults: read(Self.defaultsVariable).map { listed in
                Swift.Set(listed.split(separator: ",").map(Swift.String.init))
            },
            platform: read(Self.platformVariable) == "true",
            layer: read(Self.layerVariable).flatMap(Rule.Repository.Layer.init(rawValue:)),
            namespaces: read(Self.namespacesVariable).map { listed in
                Swift.Set(listed.split(separator: ",").map(Swift.String.init))
            },
            neighbours: Swift.Set((read(Self.neighboursVariable) ?? "").split(separator: ",").map(Swift.String.init))
        )
    }

    public func with(defaults: Swift.Set<Swift.String>?) -> Self {
        Self(
            kind: kind,
            published: published,
            defaults: defaults,
            platform: platform,
            layer: layer,
            namespaces: namespaces,
            neighbours: neighbours,
            upstream: upstream
        )
    }

    public func with(upstream: Upstream?) -> Self {
        Self(
            kind: kind,
            published: published,
            defaults: defaults,
            platform: platform,
            layer: layer,
            namespaces: namespaces,
            neighbours: neighbours,
            upstream: upstream
        )
    }

    public var environment: [Swift.String: Swift.String] {
        var variables = [Self.kindVariable: kind, Self.visibilityVariable: published ? "public" : "private"]
        if let defaults { variables[Self.defaultsVariable] = defaults.sorted().joined(separator: ",") }
        if platform { variables[Self.platformVariable] = "true" }
        if let layer { variables[Self.layerVariable] = layer.rawValue }
        if let namespaces { variables[Self.namespacesVariable] = namespaces.sorted().joined(separator: ",") }
        if !neighbours.isEmpty { variables[Self.neighboursVariable] = neighbours.sorted().joined(separator: ",") }
        return variables
    }
}
