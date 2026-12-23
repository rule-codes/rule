#if Command
    package import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Readme {
        // UNFROZEN: the laws record is still being designed and will gain fields.
        package struct Laws: Sendable, Hashable {
            package let functions: [Function]

            package init(functions: [Function] = []) {
                self.functions = functions
            }
        }
    }

    extension Rule.Readme.Laws {
        package init(sources: [Swift.String]) {
            var names: Swift.Set<Swift.String> = []
            for text in sources {
                let visitor = Visitor()
                visitor.walk(Parser.parse(source: text))
                names.formUnion(visitor.functions.map(\.name))
            }
            self.init(functions: names.sorted().map { Function(name: $0) })
        }
    }
#endif
