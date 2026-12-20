public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `architecture namespace shape` = Lint.Rule(
        id: "architecture namespace shape",
        default: .warning,
        controls: [
            .init(
                id: "architecture namespace shape instance member",
                source: "public enum Render { public func run() {} }",
                path: "Sources/Architecture Core/InstanceMember.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "architecture namespace shape static member",
                source: "public enum Render { public static func run() {} }",
                path: "Sources/Architecture Core/StaticMember.swift",
                expectation: .clean
            ),
            .init(
                id: "architecture namespace shape inhabited enum",
                source: "public enum Render { case ready; public func run() {} }",
                path: "Sources/Architecture Core/InhabitedEnum.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            Lint.Syntax.collect(
                EnumDeclSyntax.self,
                in: source.tree,
                where: { node in
                    node.inheritanceClause == nil
                        && !node.memberBlock.members.contains { $0.decl.is(EnumCaseDeclSyntax.self) }
                }
            )
            .flatMap { node in
                node.memberBlock.members.compactMap { member in
                    architectureNamespaceShapeInstanceMember(member.decl).map { offender in
                        source.record(
                            at: offender,
                            severity: severity,
                            identifier: "architecture namespace shape",
                            message: architectureNamespaceShapeMessage
                        )
                    }
                }
            }
        }
    )
}

private let architectureNamespaceShapeMessage: Swift::String =
    "[architecture namespace shape] [ARCH-FOUND-001]: a caseless enum is a "
    + "namespace — it is uninhabited, so this instance member can never be "
    + "called. Either mark the member `static` (namespace intent) or make the "
    + "type inhabited: add cases, or declare a `struct` (value intent)."

private func architectureNamespaceShapeInstanceMember(
    _ declaration: DeclSyntax
) -> Syntax? {
    if let function = declaration.as(FunctionDeclSyntax.self) {
        return architectureNamespaceShapeIsTypeMember(function.modifiers)
            ? nil : Syntax(function)
    }
    if let variable = declaration.as(VariableDeclSyntax.self) {
        return architectureNamespaceShapeIsTypeMember(variable.modifiers)
            ? nil : Syntax(variable)
    }
    if let subscriptDeclaration = declaration.as(SubscriptDeclSyntax.self) {
        return architectureNamespaceShapeIsTypeMember(subscriptDeclaration.modifiers)
            ? nil : Syntax(subscriptDeclaration)
    }
    if let initializer = declaration.as(InitializerDeclSyntax.self) {
        return Syntax(initializer)
    }
    return nil
}

private func architectureNamespaceShapeIsTypeMember(
    _ modifiers: DeclModifierListSyntax
) -> Swift::Bool {
    modifiers.contains { modifier in
        modifier.name.tokenKind == .keyword(.static) || modifier.name.tokenKind == .keyword(.class)
    }
}
