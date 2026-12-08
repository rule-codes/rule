internal import Lint
internal import Linter_Rule_Scope
internal import SwiftParser
package import SwiftSyntax
internal import Synchronization

extension Lint.Feature.Computed {
    final class Collector: SyntaxVisitor {
        var names: Swift::Set<Swift::String> = []

        override func visit(_ node: PatternBindingSyntax) -> SyntaxVisitorContinueKind {
            if Lint.Feature.Computed.isComputed(node), Lint.Feature.Computed.isInState(node),
                let name = node.pattern.as(IdentifierPatternSyntax.self)?.identifier.text
            {
                names.insert(name)
            }
            return .visitChildren
        }
    }
}
