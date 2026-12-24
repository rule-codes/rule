#if Command
    internal import Rule
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Break {
        package struct Uses: Sendable, Hashable {
            var sizes: Swift.Set<Swift.String> = []
            var others: Swift.Set<Swift.String> = []
        }
    }

    extension Rule.Break.Uses {
        package init(_ texts: some Swift.Sequence<Swift.String>) {
            self.init()
            for text in texts {
                let own = Self(in: Syntax(Parser.parse(source: text)))
                sizes.formUnion(own.sizes)
                others.formUnion(own.others)
            }
        }

        init(in node: Syntax) {
            let visitor = Visitor()
            visitor.walk(node)
            self = visitor.uses
        }

        func isSize(_ name: Swift.String) -> Swift.Bool { sizes.contains(name) && !others.contains(name) }
    }
#endif
