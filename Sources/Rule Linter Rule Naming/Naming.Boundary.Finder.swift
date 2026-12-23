#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Naming.Boundary {
        internal enum Finder {}
    }

    extension Naming.Boundary.Finder {
        internal static func tokens(in tree: SourceFileSyntax) -> [TokenSyntax] {
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree, where: Naming.Boundary.isC).flatMap { node in
                node.arguments.flatMap { argument -> [TokenSyntax] in
                    let (value, conversions) = Naming.Boundary.core(of: argument.expression)
                    if let access = value.as(MemberAccessExprSyntax.self), access.base != nil,
                        access.declName.baseName.text == "rawValue"
                    {
                        return [access.declName.baseName] + conversions
                    }
                    if let reference = value.as(DeclReferenceExprSyntax.self),
                        let parameter = Naming.Boundary.parameter(named: reference.baseName.text, at: Syntax(node))
                    {
                        return [parameter.firstName]
                    }
                    return []
                }
            }
        }
    }
#endif
