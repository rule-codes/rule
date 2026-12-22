public import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {

    public static let `static condition` = Lint.Rule(
        id: "static condition",
        default: .warning,
        controls: [
            .init(
                id: "static condition with a parameter",
                source: """
                    extension Item {
                      static func of(_ owner: Int) -> SQL.Where<Self> { Self.where { $0.owner.eq(owner) } }
                    }
                    """,
                path: "Sources/Controls SQL/Item.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "static condition as an extension on the query",
                source: """
                    extension SQL.Where where From == Item {
                      func of(_ owner: Int) -> Self { self.where { $0.owner.eq(owner) } }
                    }
                    """,
                path: "Sources/Controls SQL/Item.swift",
                expectation: .clean
            ),
            .init(
                id: "static condition that is a finished statement",
                source: """
                    extension Item {
                      static func cancel(_ id: Int) -> some SQL.Statement<()> { Self.where { $0.id.eq(id) }.delete() }
                    }
                    """,
                path: "Sources/Controls SQL/Item.swift",
                expectation: .clean
            ),
            .init(
                id: "static condition in a test file",
                source: """
                    extension Item {
                      static func of(_ owner: Int) -> SQL.Where<Self> { Self.where { $0.owner.eq(owner) } }
                    }
                    """,
                path: "Tests/Controls SQL Tests/Item Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard !Lint.Scope.Target.isTest(source.path) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let findings = StaticConditionVisitor.names(in: source.tree).map { name in
                Lint.Scope.record(
                    at: name,
                    in: source,
                    severity: severity,
                    identifier: "static condition",
                    message: `static condition message`
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

package let `static condition message`: Swift::String =
    "[static condition]: checks every static function outside `Tests/` that takes a parameter and returns a `SQL.Where` of "
    + "the type it stands in; it has no exemption list. Such a condition does not chain, so the next question writes it "
    + "again. Fix: make it a method on the query, `extension SQL.Where where From == Record { func of(_ owner: Int) -> Self "
    + "{ self.where { $0.owner.eq(owner) } } }`, and call it as `Record.all.of(owner)`."

internal enum StaticConditionVisitor {}

extension StaticConditionVisitor {
    static func names(in tree: SourceFileSyntax) -> [TokenSyntax] {
        Lint.Syntax.collect(FunctionDeclSyntax.self, in: tree).compactMap { node in
            guard node.modifiers.contains(where: { $0.name.text == "static" }),
                !node.signature.parameterClause.parameters.isEmpty,
                let from = from(node.signature.returnClause?.type),
                let owner = owner(of: Syntax(node)),
                from == "Self" || from == owner
            else { return nil }
            return node.name
        }
    }

    private static func from(_ type: TypeSyntax?) -> Swift::String? {
        guard let member = type?.as(MemberTypeSyntax.self), member.name.text == "Where",
            let base = member.baseType.as(IdentifierTypeSyntax.self), base.name.text == "SQL",
            let arguments = member.genericArgumentClause?.arguments, arguments.count == 1
        else { return nil }
        return arguments.first?.argument.trimmedDescription
    }

    private static func owner(of node: Syntax) -> Swift::String? {
        var current = node.parent
        while let scope = current {
            if let declaration = scope.as(ExtensionDeclSyntax.self) { return declaration.extendedType.trimmedDescription }
            if let declaration = scope.as(StructDeclSyntax.self) { return declaration.name.text }
            if let declaration = scope.as(EnumDeclSyntax.self) { return declaration.name.text }
            current = scope.parent
        }
        return nil
    }
}
