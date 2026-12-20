public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `tag suffix` = Lint.Rule(
        id: "tag suffix",
        default: .warning,
        controls: [
            .init(
                id: "tag suffix phantom type",
                source: "struct CardinalTag {}",
                path: "Sources/Naming Core/PhantomTag.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "tag suffix concept name",
                source: "struct Cardinal {}",
                path: "Sources/Naming Core/ConceptName.swift",
                expectation: .clean
            ),
            .init(
                id: "tag suffix data type",
                source: "struct XMLTag { let name: String }",
                path: "Sources/Naming Core/DataType.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            namingTagRecords(source, severity)
        }
    )
}

private let namingTagMessage: Swift::String =
    "[tag suffix] [API-NAME-010]: phantom-type tags MUST use the concept name "
    + "directly (`enum Cardinal {}`, `struct Millimeter {}`), never a `Tag` suffix."

internal func namingTagRecords(
    _ source: borrowing Lint.Source.Parsed,
    _ severity: Diagnostic.Severity
) -> [Diagnostic.Record] {
    var matches: [Diagnostic.Record] = []
    Lint.Syntax.walk(in: source.tree) { node in
        let name: TokenSyntax? =
            if let decl = node.as(StructDeclSyntax.self), !namingHasStoredInstanceProperty(decl.memberBlock) {
                decl.name
            } else if let decl = node.as(EnumDeclSyntax.self), !namingHasEnumCase(decl.memberBlock) {
                decl.name
            } else {
                nil
            }
        if let name, name.text.hasSuffix("Tag"), name.text != "Tag" {
            matches.append(
                source.record(
                    at: name.positionAfterSkippingLeadingTrivia,
                    severity: severity,
                    identifier: "tag suffix",
                    message: namingTagMessage
                )
            )
        }
        return .visitChildren
    }
    return matches
}
