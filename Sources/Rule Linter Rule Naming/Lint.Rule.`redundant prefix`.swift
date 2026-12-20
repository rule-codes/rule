public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `redundant prefix` = Lint.Rule(
        id: "redundant prefix",
        default: .warning,
        controls: [
            .init(
                id: "redundant prefix nested name",
                source: "enum Walk { struct WalkOptions {} }",
                path: "Sources/Naming Core/NestedPrefix.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "redundant prefix nested leaf",
                source: "enum Walk { struct Options {} }",
                path: "Sources/Naming Core/NestedLeaf.swift",
                expectation: .clean
            ),
            .init(
                id: "redundant prefix top level",
                source: "struct WalkOptions {}",
                path: "Sources/Naming Core/TopLevel.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            namingRedundantPrefixNames(in: source.tree).map { name in
                Lint.Scope.record(
                    at: name,
                    in: source,
                    severity: severity,
                    identifier: "redundant prefix",
                    message: namingRedundantPrefixMessage
                )
            }
        }
    )
}

private let namingRedundantPrefixMessage: Swift::String =
    "[redundant prefix] [API-NAME-013]: nested declaration name has a "
    + "redundant prefix that matches the enclosing namespace. Drop the "
    + "prefix — the containing type already supplies the context."

private func namingRedundantPrefixScopeName(_ node: Syntax) -> Swift::String? {
    if let extensionDecl = node.as(ExtensionDeclSyntax.self) {
        let type = extensionDecl.extendedType
        if let identifier = type.as(IdentifierTypeSyntax.self) { return identifier.name.text }
        if let member = type.as(MemberTypeSyntax.self) { return member.name.text }
        return ""
    }
    return namingRedundantPrefixDeclName(node)?.text
}

private func namingRedundantPrefixDeclName(_ node: Syntax) -> TokenSyntax? {
    node.as(StructDeclSyntax.self)?.name ?? node.as(ClassDeclSyntax.self)?.name
        ?? node.as(EnumDeclSyntax.self)?.name ?? node.as(ActorDeclSyntax.self)?.name
        ?? node.as(ProtocolDeclSyntax.self)?.name
}

private func namingRedundantPrefixNames(in tree: SourceFileSyntax) -> [TokenSyntax] {
    var names: [TokenSyntax] = []
    Lint.Syntax.walk(in: tree) { node in
        guard let token = namingRedundantPrefixDeclName(node),
            let enclosing = sequence(first: node, next: \.parent).dropFirst()
                .lazy.compactMap(namingRedundantPrefixScopeName).first,
            !enclosing.isEmpty
        else { return .visitChildren }
        let declName = token.text
        guard declName.count > enclosing.count, declName.hasPrefix(enclosing) else { return .visitChildren }
        let suffixStart = declName.index(declName.startIndex, offsetBy: enclosing.count)
        if declName[suffixStart].isUppercase { names.append(token) }
        return .visitChildren
    }
    return names
}
