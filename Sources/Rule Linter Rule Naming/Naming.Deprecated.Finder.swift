#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Naming.Deprecated {
        internal enum Finder {}
    }

    extension Naming.Deprecated.Finder {
        internal static func spans(in tree: SourceFileSyntax) -> [Range<AbsolutePosition>] {
            var spans: [Range<AbsolutePosition>] = []
            Lint.Syntax.walk(in: tree) { node in
                guard let declaration = declaration(node), Naming.Deprecated.marks(declaration.attributes) else {
                    return .visitChildren
                }
                spans.append(node.positionAfterSkippingLeadingTrivia..<node.endPositionBeforeTrailingTrivia)
                return .skipChildren
            }
            return spans
        }

        private static func declaration(_ node: Syntax) -> (any WithAttributesSyntax)? {
            switch node.kind {
            case .functionDecl, .initializerDecl, .deinitializerDecl, .variableDecl, .subscriptDecl,
                .typeAliasDecl, .associatedTypeDecl, .structDecl, .enumDecl, .classDecl, .actorDecl,
                .protocolDecl, .extensionDecl, .enumCaseDecl, .macroDecl:
                node.asProtocol((any WithAttributesSyntax).self)

            default:
                nil
            }
        }
    }
#endif
