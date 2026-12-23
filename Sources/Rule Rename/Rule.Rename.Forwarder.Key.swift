#if Command
    internal import Product_Macro
    package import Rule
    internal import SwiftSyntax

    extension Rule.Rename.Forwarder {
        @Memberwise
        package struct Key: Sendable, Hashable {
            package let name: Swift.String
            package let target: Swift.String
            package let rewrite: Swift.Bool

            package init(_ site: Rule.Rename.Site) {
                self.init(name: Rule.Rename.Name(site.old).last, target: site.new, rewrite: site.rewrite)
            }
        }
    }
#endif
