#if Manifest
    internal import SwiftSyntax

    extension Manifest {
        final class Calls: SyntaxVisitor {
            private var found: [FunctionCallExprSyntax] = []

            override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
                found.append(node)
                return .visitChildren
            }

            static func all(in tree: some SyntaxProtocol) -> [FunctionCallExprSyntax] {
                let calls = Calls(viewMode: .sourceAccurate)
                calls.walk(tree)
                return calls.found
            }
        }
    }
#endif
