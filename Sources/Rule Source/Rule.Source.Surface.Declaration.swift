#if Command
    internal import Product_Macro
    internal import Rule
    internal import SwiftSyntax

    extension Rule.Source.Surface {
        @Memberwise
        struct Declaration {
            let key: Swift.String
            let parts: [Syntax]
            let renames: [Syntax]
        }
    }

    extension Rule.Source.Surface.Declaration {
        func passes(at position: AbsolutePosition, in upstream: Rule.Repository.Standing.Upstream) -> Swift.Bool {
            if renames.contains(where: { Self.holds($0, position) }) { return upstream.renamed.contains(key) }
            let signature = parts.contains { Self.holds($0, position) && !Self.attributed($0, at: position) }
            return signature && upstream.declarations.contains(key)
        }

        static func holds(_ node: Syntax, _ position: AbsolutePosition) -> Swift.Bool {
            node.positionAfterSkippingLeadingTrivia <= position && position < node.endPositionBeforeTrailingTrivia
        }

        private static func attributed(_ node: Syntax, at position: AbsolutePosition) -> Swift.Bool {
            if node.is(AttributeSyntax.self) { return true }
            return node.children(viewMode: .sourceAccurate).contains { child in
                holds(child, position) && attributed(child, at: position)
            }
        }
    }
#endif
