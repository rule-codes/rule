public import Rule

extension Rule.Rename {
    public struct Refusal: Swift.Error, Sendable, Hashable {
        public let site: Rule.Rename.Site
        public let reason: Swift.String

        public init(site: Rule.Rename.Site, reason: Swift.String) {
            self.site = site
            self.reason = reason
        }
    }
}
