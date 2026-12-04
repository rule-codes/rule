public import Rule_Model

extension Rule.Rename {
    /// A site the rename leaves as it is, and why: the compiler's place holds another token, or the new name's
    /// labels do not fit the call as it is written (a defaulted argument, a variadic one).
    public struct Refusal: Swift.Error, Sendable, Hashable {
        public let site: Rule.Rename.Site
        public let reason: Swift.String

        public init(site: Rule.Rename.Site, reason: Swift.String) {
            self.site = site
            self.reason = reason
        }
    }
}
