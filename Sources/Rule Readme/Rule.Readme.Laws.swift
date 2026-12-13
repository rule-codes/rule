package import Rule
import SwiftParser
import SwiftSyntax

extension Rule.Readme {
    // UNFROZEN: the laws record is still being designed and will gain fields.
    package struct Laws: Sendable, Hashable {
        package let functions: [Function]
        package let statements: [Swift.String]

        package init(functions: [Function] = [], statements: [Swift.String] = []) {
            self.functions = functions
            self.statements = statements
        }
    }
}

extension Rule.Readme.Laws {
    package init(sources: [Swift.String]) {
        var functions: [Function] = []
        var statements: [Swift.String] = []
        for text in sources {
            let visitor = Visitor()
            visitor.walk(Parser.parse(source: text))
            functions += visitor.functions
            statements += visitor.statements
        }
        var merged: [Swift.String: Swift.Set<Swift.String>] = [:]
        for function in functions { merged[function.name, default: []].formUnion(function.types) }
        self.init(
            functions: merged.keys.sorted().map { Function(name: $0, types: merged[$0] ?? []) },
            statements: statements.filter { !$0.isEmpty }
        )
    }

    package func covers(protocol name: Swift.String) -> Swift.Bool {
        let full = name.filter { $0 != "`" }
        return functions.contains { function in
            function.types.contains { $0 == full || full.hasSuffix("." + $0) }
        }
    }

    static func chains(_ tokens: [TokenSyntax]) -> Swift.Set<Swift.String> {
        var chains: Swift.Set<Swift.String> = []
        var chain: [Swift.String] = []
        var dotted = false
        for token in tokens {
            if token.tokenKind.isIdentifier || (dotted && token.tokenKind.isKeyword) {
                if !dotted, !chain.isEmpty {
                    chains.insert(chain.joined(separator: "."))
                    chain = []
                }
                chain.append(token.text.filter { $0 != "`" })
                dotted = false
            } else if token.tokenKind == .period, !chain.isEmpty {
                dotted = true
            } else {
                if !chain.isEmpty { chains.insert(chain.joined(separator: ".")) }
                chain = []
                dotted = false
            }
        }
        if !chain.isEmpty { chains.insert(chain.joined(separator: ".")) }
        return chains
    }
}

extension TokenKind {
    fileprivate var isIdentifier: Swift.Bool {
        if case .identifier = self { return true }
        return false
    }
}

extension TokenKind {
    fileprivate var isKeyword: Swift.Bool {
        if case .keyword = self { return true }
        return false
    }
}
