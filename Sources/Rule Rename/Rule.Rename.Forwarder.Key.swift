package import Rule
internal import SwiftSyntax

extension Rule.Rename.Forwarder {
    package struct Key: Sendable, Hashable {
        package let name: Swift.String
        package let target: Swift.String
        package let rewrite: Swift.Bool

        package init(name: Swift.String, target: Swift.String, rewrite: Swift.Bool) {
            self.name = name
            self.target = target
            self.rewrite = rewrite
        }

        package init(_ site: Rule.Rename.Site) {
            self.init(name: Rule.Rename.Name(site.old).last, target: site.new, rewrite: site.rewrite)
        }
    }
}
