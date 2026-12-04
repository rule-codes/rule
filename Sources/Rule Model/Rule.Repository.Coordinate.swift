public import GitHub

extension Rule.Repository {
    /// A repository of rule-codes.
    public struct Coordinate: Swift.Hashable, Swift.Sendable {
        public let name: Swift.String
        /// The layer the repository states with `layer:` in its own `.github/metadata.yaml`, or `nil` when it states
        /// none.
        public let layer: Rule.Layer?

        public init(name: Swift.String, layer: Rule.Layer? = nil) {
            self.name = name
            self.layer = layer
        }

        /// The repository `repository` names when it states `layer` in its own `.github/metadata.yaml`, or `nil` when
        /// it is outside rule-codes.
        public init?(_ repository: GitHub::GitHub.Repository.Slug, layer: Rule.Layer? = nil) {
            let components = repository.description.split(separator: "/", omittingEmptySubsequences: false)
            guard components.count == 2, !components[1].isEmpty, components[0] == Rule.organization
            else { return nil }
            self.init(name: Swift.String(components[1]), layer: layer)
        }
    }
}

extension Rule.Repository.Coordinate {
    public static let variable: Swift.String = "RULE_REPOSITORY"

    public var description: Swift.String { "\(Rule.organization)/\(name)" }

    /// The lint bundle the repository lints under: its layer's, and `rule` when it states none.
    public var bundle: Swift.String { layer?.bundle ?? "rule" }

    /// The lint bundle `repository` lints under when it states `layer` in its own `.github/metadata.yaml`: a
    /// repository outside rule-codes, or none named, is `rule`. A repository that states `class: product` lints
    /// under `product`, in any organization.
    public static func bundle(
        of repository: GitHub::GitHub.Repository.Slug?,
        layer: Rule.Layer?,
        kind: Swift.String = ""
    ) -> Swift.String {
        if kind == "product" { return "product" }
        return repository.flatMap { Self($0, layer: layer) }?.bundle ?? "rule"
    }
}
