public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `single type namespace` = Lint.Rule(
        id: "single type namespace",
        default: .warning,
        controls: [
            .init(
                id: "single type namespace one type",
                source: "public enum Cooperative { public struct Executor {} }",
                path: "Sources/Naming Core/SingleNestedType.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "single type namespace one type in tests",
                source: "public enum Cooperative { public struct Executor {} }",
                path: "Tests/Naming Core Tests/SingleNestedType.swift",
                expectation: .clean
            ),
            .init(
                id: "single type namespace two types",
                source: "public enum Cooperative { public struct Executor {}; public struct Scheduler {} }",
                path: "Sources/Naming Core/TwoNestedTypes.swift",
                expectation: .clean
            ),
            .init(
                id: "single type namespace inhabited enum",
                source: "public enum State { case ready; public struct Metadata {} }",
                path: "Sources/Naming Core/InhabitedEnum.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            if source.file.name.path.split(separator: "/", omittingEmptySubsequences: true).dropLast().contains("Tests") {
                return []
            }
            return Lint.Syntax.collect(EnumDeclSyntax.self, in: source.tree, where: namingIsSingleTypeNamespace)
                .map { node in
                    Lint.Scope.record(
                        at: node.name,
                        in: source,
                        severity: severity,
                        identifier: "single type namespace",
                        message: namingSingleTypeNamespaceMessage
                    )
                }
        }
    )
}

private let namingSingleTypeNamespaceMessage: Swift::String =
    "[single type namespace] [API-NAME-001a]: caseless-enum namespace "
    + "contains exactly one nested type — that's a *variant label*, "
    + "not a namespace. Promote the inner type and nest the label "
    + "under its parent: `extension <InnerType> { public struct <Label> "
    + "{ ... } }`."

private func namingIsSingleTypeNamespace(_ node: EnumDeclSyntax) -> Swift::Bool {
    var typeCount = 0
    for member in node.memberBlock.members {
        let decl = member.decl
        if decl.is(EnumCaseDeclSyntax.self) { return false }
        if decl.is(StructDeclSyntax.self) || decl.is(ClassDeclSyntax.self) || decl.is(EnumDeclSyntax.self)
            || decl.is(ActorDeclSyntax.self) || decl.is(ProtocolDeclSyntax.self)
        {
            typeCount += 1
        } else if !decl.is(TypeAliasDeclSyntax.self) {
            return false
        }
    }
    return typeCount == 1
}
