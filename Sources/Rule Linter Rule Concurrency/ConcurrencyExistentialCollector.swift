import Lint
internal import SwiftSyntax

/// The protocols of the `any P` existentials in a type, not counting compositions (`any P & Sendable`).
internal final class ConcurrencyExistentialCollector: SyntaxVisitor {
    var protocols: [Swift::String] = []

    override func visit(_ node: SomeOrAnyTypeSyntax) -> SyntaxVisitorContinueKind {
        if node.someOrAnySpecifier.text == "any", let name = concurrencyLeafName(node.constraint) {
            protocols.append(name)
        }
        return .skipChildren
    }
}
