#if Command
    internal import Rule
    import SwiftSyntax

    extension Rule.Laws.Visitor {
        final class Types: SyntaxVisitor {
            var paths: [[Swift.String]] = []

            override func visit(_ node: IdentifierTypeSyntax) -> SyntaxVisitorContinueKind {
                paths.append([Rule.Laws.Visitor.plain(node.name)])
                return .visitChildren
            }

            override func visit(_ node: MemberTypeSyntax) -> SyntaxVisitorContinueKind {
                guard let path = Rule.Laws.Visitor.path(of: TypeSyntax(node)) else { return .visitChildren }
                paths.append(path)
                var base: TypeSyntax? = TypeSyntax(node)
                while let type = base {
                    let member = type.as(MemberTypeSyntax.self)
                    if let arguments = member?.genericArgumentClause ?? type.as(IdentifierTypeSyntax.self)?.genericArgumentClause { walk(arguments) }
                    base = member?.baseType
                }
                return .skipChildren
            }
        }
    }
#endif
