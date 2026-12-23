#if Command
    import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Readme.Manifest {

        final class Visitor: SyntaxVisitor {
            var package: FunctionCallExprSyntax?

            init() {
                super.init(viewMode: .sourceAccurate)
            }

            override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
                if package == nil, node.calledExpression.trimmedDescription == "Package" { package = node }
                return .visitChildren
            }
        }
    }
#endif
