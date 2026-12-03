public import GitHub

extension Institute.Repository {
    /// A repository of rule-codes.
    public struct Coordinate: Swift.Hashable, Swift.Sendable {
        public let name: Swift.String
        /// The layer the repository states with `layer:` in its own `.github/metadata.yaml`, or `nil` when it states
        /// none.
        public let layer: Institute.Layer?

        public init(name: Swift.String, layer: Institute.Layer? = nil) {
            self.name = name
            self.layer = layer
        }

        /// The repository `repository` names when it states `layer` in its own `.github/metadata.yaml`, or `nil` when
        /// it is outside rule-codes.
        public init?(_ repository: GitHub::GitHub.Repository.Slug, layer: Institute.Layer? = nil) {
            let components = repository.description.split(separator: "/", omittingEmptySubsequences: false)
            guard components.count == 2, !components[1].isEmpty, components[0] == Institute.organization
            else { return nil }
            self.init(name: Swift.String(components[1]), layer: layer)
        }
    }
}

extension Institute.Repository.Coordinate {
    public static let variable: Swift.String = "INSTITUTE_REPOSITORY"

    public var description: Swift.String { "\(Institute.organization)/\(name)" }

    /// The lint bundle the repository lints under: its layer's, and `institute` when it states none.
    public var bundle: Swift.String { layer?.bundle ?? "institute" }

    /// The lint bundle `repository` lints under when it states `layer` in its own `.github/metadata.yaml`: a
    /// repository outside rule-codes, or none named, is `institute`. A repository that states `class: product` lints
    /// under `product`, in any organization.
    public static func bundle(
        of repository: GitHub::GitHub.Repository.Slug?,
        layer: Institute.Layer?,
        kind: Swift.String = ""
    ) -> Swift.String {
        if kind == "product" { return "product" }
        return repository.flatMap { Self($0, layer: layer) }?.bundle ?? "institute"
    }
}
