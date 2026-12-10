public import Rule

extension Rule.Fork.Oracle {
    public struct Subject: Swift.Sendable, Swift.Hashable {
        public var repository: Swift.String
        public var revision: Swift.String
        public var upstream: Swift.String
        public var matches: Swift.String

        public init(repository: Swift.String, revision: Swift.String, upstream: Swift.String, matches: Swift.String) {
            self.repository = repository
            self.revision = revision
            self.upstream = upstream
            self.matches = matches
        }
    }
}
