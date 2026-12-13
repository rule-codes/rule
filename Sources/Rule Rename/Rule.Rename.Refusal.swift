package import Rule

extension Rule.Rename {
    package struct Refusal: Swift.Error, Sendable, Hashable {
        package let site: Rule.Rename.Site
        package let reason: Swift.String

        package init(site: Rule.Rename.Site, reason: Swift.String) {
            self.site = site
            self.reason = reason
        }
    }
}
