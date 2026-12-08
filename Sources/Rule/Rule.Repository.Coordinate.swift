public import GitHub

extension Rule.Repository {
    /// A repository of rule-codes.
    public struct Coordinate: Swift.Hashable, Swift.Sendable {
        public let name: Swift.String
        /// What the repository is, as it states it with `class:` in its own `.github/metadata.yaml`, or `nil` when
        /// it states no library kind.
        public let kind: Rule.Kind?

        public init(name: Swift.String, kind: Rule.Kind? = nil) {
            self.name = name
            self.kind = kind
        }

        /// The repository `repository` names, of kind `kind`, or `nil` when it is outside rule-codes.
        public init?(_ repository: GitHub::GitHub.Repository.Slug, kind: Rule.Kind? = nil) {
            let components = repository.description.split(separator: "/", omittingEmptySubsequences: false)
            guard components.count == 2, !components[1].isEmpty, components[0] == Rule.organization
            else { return nil }
            self.init(name: Swift.String(components[1]), kind: kind)
        }
    }
}

extension Rule.Repository.Coordinate {
    public static let variable: Swift.String = "RULE_REPOSITORY"

    public var description: Swift.String { "\(Rule.organization)/\(name)" }

    /// The lint bundle the repository lints under: its kind's, and `rule` when it states none.
    public var bundle: Swift.String { kind?.bundle ?? "rule" }

    /// The lint bundle of a repository that states `kind` with `class:`, in any organization: `product` for a
    /// product, the library kind's bundle for a library, and `rule` otherwise.
    public static func bundle(kind: Swift.String) -> Swift.String {
        if kind == "product" { return "product" }
        return Rule.Kind(name: kind)?.bundle ?? "rule"
    }
}
