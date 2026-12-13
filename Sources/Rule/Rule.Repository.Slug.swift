extension Rule.Repository {
    public struct Slug: Swift.Sendable, Swift.Hashable {
        public let owner: Swift.String
        public let name: Swift.String

        public init(owner: Swift.String, name: Swift.String) {
            self.owner = owner
            self.name = name
        }

        public init?(_ text: some Swift.StringProtocol) {
            let parts = text.split(separator: "/", omittingEmptySubsequences: false)
            guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else { return nil }
            self.init(owner: Swift.String(parts[0]), name: Swift.String(parts[1]))
        }
    }
}

extension Rule.Repository.Slug: Swift.CustomStringConvertible {
    public var description: Swift.String { "\(owner)/\(name)" }
}
