package import Rule
import SwiftParser
import SwiftSyntax

extension Rule.Readme {
    package struct Contract: Sendable, Hashable {
        package let name: Swift.String
        package let operations: [Operation]

        package init(name: Swift.String, operations: [Operation]) {
            self.name = name
            self.operations = operations
        }
    }
}

extension Rule.Readme {
    package static func contracts(in sources: [Swift.String]) -> [Contract] {
        let visitor = Contract.Visitor()
        for text in sources { visitor.walk(Parser.parse(source: text)) }
        return visitor.declared.map { declared in
            Contract(
                name: declared.name,
                operations: declared.requirements.map { requirement in
                    let symbol = declared.name + "." + requirement.symbol
                    let route =
                        visitor.routes[symbol]
                        ?? visitor.routes.keys.sorted().first { $0.hasSuffix("." + symbol) || symbol.hasSuffix("." + $0) }.flatMap { visitor.routes[$0] }
                    return Contract.Operation(
                        name: requirement.name,
                        method: route?.method,
                        path: route.map { $0.path(naming: requirement.parameters) }
                    )
                }
            )
        }
        .filter { !$0.operations.isEmpty }
        .sorted { $0.name < $1.name }
    }
}
