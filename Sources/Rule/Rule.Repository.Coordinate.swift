public import GitHub

extension Rule.Repository {
    public struct Coordinate: Swift.Hashable, Swift.Sendable {
        public let name: Swift.String
        public let kind: Rule.Kind?

        public init(name: Swift.String, kind: Rule.Kind? = nil) {
            self.name = name
            self.kind = kind
        }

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

    public static func bundle(kind: Swift.String) -> Swift.String {
        ["product", "instance", "host", "house", "film", "statute-composition"].contains(kind) ? "product" : "rule"
    }
}
