public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `property named flags` = Lint.Rule(
        id: "property named flags",
        default: .warning,
        controls: [
            .init(
                id: "property named flags option set",
                source: "struct OpenFlags: OptionSet { let rawValue: Int }",
                path: "Sources/Naming Core/FlagsOptionSet.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "property named flags options convention",
                source: "struct OpenOptions: OptionSet { let rawValue: Int }",
                path: "Sources/Naming Core/OptionsOptionSet.swift",
                expectation: .clean
            ),
            .init(
                id: "property named flags non option set",
                source: "struct DebugFlags { var verbose: Bool }",
                path: "Sources/Naming Core/NonOptionSet.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            Lint.Syntax.collect(
                StructDeclSyntax.self,
                in: source.tree,
                where: { node in
                    guard node.name.text.hasSuffix("Flags"), let inheritance = node.inheritanceClause else {
                        return false
                    }
                    return namingOptionsConformsToOptionSet(inheritance)
                }
            )
            .map { node in
                Lint.Scope.record(
                    at: node.name,
                    in: source,
                    severity: severity,
                    identifier: "property named flags",
                    message: namingOptionsMessage
                )
            }
        }
    )
}

private let namingOptionsMessage: Swift::String =
    "[property named flags] [API-NAME-011]: an `OptionSet` type named with "
    + "the `Flags` suffix uses C-speak. The rule.codes convention is `.Options` "
    + "(e.g., `File.Open.Options`, `Walk.Options`)."

private func namingOptionsConformsToOptionSet(_ clause: InheritanceClauseSyntax) -> Swift::Bool {
    for entry in clause.inheritedTypes {
        if let identifier = entry.type.as(IdentifierTypeSyntax.self),
            identifier.name.text == "OptionSet"
        {
            return true
        }
        if let member = entry.type.as(MemberTypeSyntax.self),
            member.name.text == "OptionSet",
            let base = member.baseType.as(IdentifierTypeSyntax.self),
            base.name.text == "Swift"
        {
            return true
        }
    }
    return false
}
