public import Rule

extension Rule.Fork.Oracle {
    public struct Subject: Swift.Sendable, Swift.Hashable {
        public var repository: Swift.String
        public var revision: Swift.String
        public var upstream: Swift.String
        public var matches: Swift.String
        public var tag: Swift.String

        public init(
            repository: Swift.String,
            revision: Swift.String,
            upstream: Swift.String,
            matches: Swift.String,
            tag: Swift.String? = nil
        ) {
            self.repository = repository
            self.revision = revision
            self.upstream = upstream
            self.matches = matches
            self.tag = tag ?? matches
        }
    }
}
