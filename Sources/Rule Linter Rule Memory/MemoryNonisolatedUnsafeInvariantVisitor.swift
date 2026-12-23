#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `nonisolated unsafe without invariant` = Lint.Rule(.`nonisolated unsafe without invariant`) { source in
            MemoryNonisolatedUnsafeInvariantVisitor.found(in: source.tree)
        }
    }

    internal enum MemoryNonisolatedUnsafeInvariantVisitor {
    }

    extension MemoryNonisolatedUnsafeInvariantVisitor {

        static func found(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(
                VariableDeclSyntax.self,
                in: tree,
                where: { node in
                    hasNonisolatedUnsafe(node.modifiers) && !hasAdjacentInvariantComment(node.leadingTrivia)
                }
            )
            .map { Lint.Rule.Site($0.bindingSpecifier) }
        }

        private static func hasNonisolatedUnsafe(_ modifiers: DeclModifierListSyntax) -> Bool {
            modifiers.contains { modifier in
                modifier.name.tokenKind == .keyword(.nonisolated) && modifier.detail?.detail.text == "unsafe"
            }
        }

        private static func hasAdjacentInvariantComment(_ trivia: Trivia) -> Bool {
            memoryTriviaHasAdjacentComment(trivia) { body in
                body.hasPrefix("SAFETY:") || body.hasPrefix("WHY:")
            }
        }
    }
#endif
