internal import Lint
internal import Linter_Rule_Scope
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

internal func closureParameterRecords(
    in source: borrowing Lint.Source.Parsed,
    severity: Diagnostic.Severity,
    identifier: Swift::String,
    message: Swift::String,
    positions: (FunctionParameterListSyntax) -> [AbsolutePosition]
) -> [Diagnostic.Record] {
    var lists: [FunctionParameterListSyntax] = []
    Lint.Syntax.walk(in: source.tree) { node in
        if let function = node.as(FunctionDeclSyntax.self) {
            lists.append(function.signature.parameterClause.parameters)
        } else if let initializer = node.as(InitializerDeclSyntax.self) {
            lists.append(initializer.signature.parameterClause.parameters)
        }
        return .visitChildren
    }
    return lists.flatMap(positions).map { position in
        source.record(at: position, severity: severity, identifier: identifier, message: message)
    }
}
