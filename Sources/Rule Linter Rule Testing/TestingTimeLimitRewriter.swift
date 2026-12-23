#if Command
    internal import SwiftSyntax

    internal final class TestingTimeLimitRewriter: SyntaxRewriter {
        var changed: Swift::Bool = false

        override func visit(_ node: AttributeSyntax) -> AttributeSyntax {
            guard ["Test", "Suite", "Testing.Test", "Testing.Suite"].contains(node.attributeName.trimmedDescription),
                case .argumentList(let arguments) = node.arguments
            else { return node }
            var kept = arguments.filter { argument in
                argument.label != nil || `Testing Run Trait`.trait(argument.expression)?.name != "timeLimit"
            }
            guard kept.count < arguments.count else { return node }
            changed = true
            guard let last = kept.indices.last else {
                return node.with(\.leftParen, nil).with(\.arguments, nil).with(\.rightParen, nil)
                    .with(\.trailingTrivia, node.trailingTrivia)
            }
            if let first = kept.indices.first, let original = arguments.first {
                kept[first].leadingTrivia = original.leadingTrivia
            }
            if arguments.last?.trailingComma == nil {
                kept[last].trailingComma = nil
                kept[last].trailingTrivia = arguments.last?.trailingTrivia ?? []
            }
            return node.with(\.arguments, .argumentList(kept))
        }
    }
#endif
