public import Rule
internal import SwiftSyntax

extension Rule.Rename.Forwarder {
    public struct Key: Sendable, Hashable {
        public let name: Swift.String
        public let target: Swift.String
        public let rewrite: Swift.Bool

        public init(name: Swift.String, target: Swift.String, rewrite: Swift.Bool) {
            self.name = name
            self.target = target
            self.rewrite = rewrite
        }

        public init(_ site: Rule.Rename.Site) {
            self.init(name: Rule.Rename.Name(site.old).last, target: site.new, rewrite: site.rewrite)
        }
    }
}
