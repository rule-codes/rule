#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal func closureStrippingWrapperTypes(_ type: TypeSyntax) -> TypeSyntax {
        var current = type
        while let optional = current.as(OptionalTypeSyntax.self) {
            current = optional.wrappedType
        }
        while let iuo = current.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
            current = iuo.wrappedType
        }
        while let attributed = current.as(AttributedTypeSyntax.self) {
            current = attributed.baseType
        }
        return current
    }

    internal func closureParameterSites(
        in tree: SourceFileSyntax,
        passing: (Syntax) -> Bool = { _ in false },
        positions: (FunctionParameterListSyntax) -> [AbsolutePosition]
    ) -> [Lint.Rule.Site] {
        var lists: [FunctionParameterListSyntax] = []
        Lint.Syntax.walk(in: tree) { node in
            if passing(node) { return .visitChildren }
            if let function = node.as(FunctionDeclSyntax.self) {
                lists.append(function.signature.parameterClause.parameters)
            } else if let initializer = node.as(InitializerDeclSyntax.self) {
                lists.append(initializer.signature.parameterClause.parameters)
            }
            return .visitChildren
        }
        return lists.flatMap(positions).map { Lint.Rule.Site(at: $0) }
    }
#endif
