import Lint
internal import SwiftSyntax

internal final class ConcurrencyExistentialCollector: SyntaxVisitor {
    var protocols: [Swift::String] = []

    override func visit(_ node: SomeOrAnyTypeSyntax) -> SyntaxVisitorContinueKind {
        if node.someOrAnySpecifier.text == "any", let name = concurrencyLeafName(node.constraint) {
            protocols.append(name)
        }
        return .skipChildren
    }
}
