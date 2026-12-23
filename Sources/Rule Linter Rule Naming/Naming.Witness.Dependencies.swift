#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftParser
    internal import SwiftSyntax

    extension Naming.Witness {

        internal struct Dependencies {
            var urls: [Swift::String] = []
            var paths: [Swift::String] = []
        }
    }

    extension Naming.Witness.Dependencies {
        init(in tree: some SyntaxProtocol) {
            for node in Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree) {
                guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
                    member.declName.baseName.text == "package"
                else { continue }
                for argument in node.arguments {
                    guard let label = argument.label?.text, label == "url" || label == "path",
                        let literal = argument.expression.as(StringLiteralExprSyntax.self),
                        let value = literal.representedLiteralValue
                    else { continue }
                    if label == "url" { urls.append(value) } else { paths.append(value) }
                }
            }
        }
    }
#endif
