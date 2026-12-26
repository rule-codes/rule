#if Command
    import Product_Macro
    package import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Readme {
        @Memberwise
        package struct Contract: Sendable, Hashable {
            package let name: Swift.String
            package let operations: [Operation]
        }
    }

    extension Rule.Readme {
        private static func suffixes(of symbol: Swift.String) -> [Swift.String] {
            symbol.indices.compactMap { symbol[$0] == "." ? Swift.String(symbol[symbol.index(after: $0)...]) : nil }
        }

        package static func contracts(in sources: [Swift.String]) -> [Contract] {
            let visitor = Contract.Visitor()
            for text in sources { visitor.walk(Parser.parse(source: text)) }
            let bySuffix = Swift.Dictionary(
                grouping: visitor.routes.keys.flatMap { key in Self.suffixes(of: key).map { (suffix: $0, key: key) } },
                by: \.suffix
            ).mapValues { $0.map(\.key) }
            return visitor.declared.map { declared in
                Contract(
                    name: declared.name,
                    operations: declared.requirements.map { requirement in
                        let symbol = declared.name + "." + requirement.symbol
                        let route =
                            visitor.routes[symbol]
                            ?? ((bySuffix[symbol] ?? []) + Self.suffixes(of: symbol).filter { visitor.routes[$0] != nil })
                            .min().flatMap { visitor.routes[$0] }
                        return Contract.Operation(
                            name: requirement.name,
                            method: route?.method,
                            path: route.flatMap { $0.isUnread ? nil : .init($0.path(naming: requirement.parameters)) },
                            isUnread: route?.isUnread ?? false
                        )
                    }
                )
            }
            .filter { !$0.operations.isEmpty }
            .sorted { $0.name < $1.name }
        }
    }
#endif
