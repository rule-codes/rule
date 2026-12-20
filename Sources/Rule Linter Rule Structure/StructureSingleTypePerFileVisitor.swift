internal import Cardinal
public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `single type per file` = Lint.Rule(
        id: "single type per file",
        default: .warning,
        controls: [
            .init(
                id: "single type per file private helper",
                source: "struct Value: Codable { let a: Int }\nextension Value { private enum CodingKeys: String, CodingKey { case a } }\nfileprivate struct Helper {}",
                path: "Sources/Structure Core/Value.swift",
                expectation: .clean
            ),
            .init(
                id: "single type per file two declarations",
                source: "struct First {}\nstruct Second {}",
                path: "Sources/Structure Core/First.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "single type per file one declaration",
                source: "struct First {}",
                path: "Sources/Structure Core/First.swift",
                expectation: .clean
            ),
            .init(
                id: "single type per file test scope",
                source: "struct First {}\nstruct Second {}",
                path: "Tests/Structure Tests/First Tests.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let path = source.file.name.path
            for excluded in ["Tests", "Experiments", "Examples"] {
                if path == excluded
                    || path.hasPrefix("\(excluded)/")
                    || path.contains("/\(excluded)/")
                {
                    return []
                }
            }
            let visitor = StructureSingleTypePerFileVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            )
            return visitor.matches(in: source.tree)
        },
        repair: { source in structureSingleTypePerFileRepair(source) }
    )
}

@usableFromInline
internal let structureSingleTypePerFileMessage: Swift::String =
    "[single type per file] [API-IMPL-005]: each `.swift` source file MUST contain "
    + "exactly one type declaration (`struct`, `class`, `enum`, `actor`, `protocol`). "
    + "Multiple `extension` declarations of the enclosing type are permitted. "
    + "Move additional types to their own files; the file naming convention "
    + "[API-IMPL-006] requires the file name to match the type's nested path."

internal struct StructureSingleTypePerFileVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
}

extension StructureSingleTypePerFileVisitor {

    func matches(in tree: some SyntaxProtocol) -> [Diagnostic.Record] {
        var types: [(node: Syntax, position: AbsolutePosition)] = []
        Lint.Syntax.walk(in: tree) { node in
            if let clause = node.as(IfConfigClauseSyntax.self),
                let clauses = clause.parent?.as(IfConfigClauseListSyntax.self), clauses.first?.id != clause.id
            {
                return .skipChildren
            }
            if let name = Self.typeName(of: node) { types.append((node, name.positionAfterSkippingLeadingTrivia)) }
            return .visitChildren
        }
        var topLevelCount: Cardinal = .zero
        var matches: [Diagnostic.Record] = []
        for type in types {
            guard counts(type.node) else { continue }
            topLevelCount += .one
            guard topLevelCount > .one else { continue }
            matches.append(record(at: type.position))
        }
        return matches
    }

    private static func typeName(of node: Syntax) -> TokenSyntax? {
        if let declaration = node.as(StructDeclSyntax.self) { return declaration.name }
        if let declaration = node.as(ClassDeclSyntax.self) { return declaration.name }
        if let declaration = node.as(EnumDeclSyntax.self) { return declaration.name }
        if let declaration = node.as(ActorDeclSyntax.self) { return declaration.name }
        if let declaration = node.as(ProtocolDeclSyntax.self) { return declaration.name }
        return nil
    }

    private func counts(_ node: Syntax) -> Swift::Bool {
        guard structureIsFileSignificant(node) else { return false }
        if let declaration = node.asProtocol((any WithModifiersSyntax).self),
            declaration.modifiers.contains(where: {
                $0.name.tokenKind == .keyword(.private) || $0.name.tokenKind == .keyword(.fileprivate)
            })
        {
            return false
        }
        return true
    }

    private func record(at position: AbsolutePosition) -> Diagnostic.Record {
        let location = converter.location(for: position)
        return Diagnostic.Record(
            location: Source.Location(
                fileID: source.name.id,
                filePath: source.name.path,
                line: Text.Line.Number(UInt(location.line)),
                column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
            ),
            severity: severity,
            identifier: "single type per file",
            message: structureSingleTypePerFileMessage
        )
    }
}
