package import Rule
import SwiftParser
import SwiftSyntax

extension Rule {
    package enum Usage {}
}

extension Rule.Usage {
    package static func words(in source: Swift.String) -> Swift.Set<Swift.String> {
        var words: Swift.Set<Swift.String> = []
        for token in Parser.parse(source: source).tokens(viewMode: .sourceAccurate) {
            switch token.tokenKind {
            case .identifier, .keyword, .binaryOperator, .prefixOperator, .postfixOperator, .dollarIdentifier:
                words.insert(token.text.filter { $0 != "`" })

            default:
                continue
            }
        }
        return words
    }

    package static func uses(
        of names: [Name],
        by dependents: [(repository: Swift.String, words: Swift.Set<Swift.String>)]
    ) -> [Use] {
        names.map { name in
            Use(name: name, dependents: dependents.filter { $0.words.contains(name.word) }.map(\.repository))
        }
    }
}
