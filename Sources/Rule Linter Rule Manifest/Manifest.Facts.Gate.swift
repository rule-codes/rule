internal import SwiftSyntax

extension Manifest.Facts {
    package enum Gate: Sendable, Equatable {
        case none
        case gated(Swift::Set<Swift::String>)
        case open
    }
}

extension Manifest.Facts.Gate {
    init(statements: CodeBlockItemListSyntax) {
        var identifiers: Swift::Set<Swift::String> = []
        var content = false
        for statement in statements {
            if statement.item.as(ImportDeclSyntax.self) != nil { continue }
            content = true
            guard let conditional = statement.item.as(IfConfigDeclSyntax.self),
                let condition = conditional.clauses.first?.condition
            else {
                self = .open
                return
            }
            for token in condition.tokens(viewMode: .sourceAccurate) {
                if case .identifier(let name) = token.tokenKind { identifiers.insert(name) }
            }
        }
        self = content ? .gated(identifiers) : .none
    }
}
