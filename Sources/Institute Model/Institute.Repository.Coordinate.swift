public import GitHub_Standard

extension Institute.Repository {
    public struct Coordinate: Swift.Hashable, Swift.Sendable {
        public let organization: Institute.Organization
        public let name: Swift.String
        /// The layer the repository states with `layer:` in its own `.github/metadata.yaml`, or `nil` when it states
        /// none.
        public let stated: Institute.Organization.Layer?

        public init(organization: Institute.Organization, name: Swift.String) {
            self.init(organization: organization, name: name, layer: nil)
        }

        public init(organization: Institute.Organization, name: Swift.String, layer stated: Institute.Organization.Layer?) {
            self.organization = organization
            self.name = name
            self.stated = stated
        }

        public init?(_ repository: GitHub_Standard::GitHub.Repository.Slug) {
            self.init(repository, layer: nil)
        }

        /// The repository `repository` names when it states `layer` in its own `.github/metadata.yaml`, or `nil` when
        /// it is outside the Institute's organizations.
        public init?(_ repository: GitHub_Standard::GitHub.Repository.Slug, layer stated: Institute.Organization.Layer?) {
            let components = repository.description.split(separator: "/", omittingEmptySubsequences: false)
            guard components.count == 2, !components[1].isEmpty,
                let organization = Institute.Organization(rawValue: Swift.String(components[0]))
            else { return nil }
            self.init(organization: organization, name: Swift.String(components[1]), layer: stated)
        }
    }
}

extension Institute.Repository.Coordinate {
    public static let variable: Swift.String = "INSTITUTE_REPOSITORY"

    public var description: Swift.String { "\(organization.rawValue)/\(name)" }

    /// The repository's layer: the one it states in its own metadata, else its organization's. A repository in
    /// rule-codes that states none has none.
    public var layer: Institute.Organization.Layer? { stated ?? organization.layer }

    /// The lint bundle the repository lints under: its layer's, and `institute` when it has none.
    public var bundle: Swift.String { layer?.bundle ?? "institute" }

    /// The lint bundle `repository` lints under when it states `layer` in its own `.github/metadata.yaml`: the stated
    /// layer comes before its organization's, and a repository outside the Institute's organizations, or none named,
    /// is `institute`.
    public static func bundle(
        of repository: GitHub_Standard::GitHub.Repository.Slug?,
        layer: Institute.Organization.Layer?
    ) -> Swift.String {
        repository.flatMap { Self($0, layer: layer) }?.bundle ?? "institute"
    }
}
