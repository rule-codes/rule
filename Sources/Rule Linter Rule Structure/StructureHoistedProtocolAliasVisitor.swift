public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `hoisted protocol alias` = Lint.Rule(
        id: "hoisted protocol alias",
        default: .warning,
        controls: [
            .init(
                id: "hoisted protocol alias self conformance",
                source: "extension Parser.Error.Located: Parser.Error.Located.Protocol {}",
                path: "Sources/Structure Core/Located.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "hoisted protocol alias hoisted name",
                source: "extension Parser.Error.Located: _LocatedErrorProtocol {}",
                path: "Sources/Structure Core/Located.swift",
                expectation: .clean
            ),
            .init(
                id: "hoisted protocol alias consumer conformance",
                source: "extension MyError: Parser.Error.Located.Protocol {}",
                path: "Sources/Structure Core/MyError.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            StructureHoistedProtocolAliasVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            )
            .matches(in: source.tree)
        }
    )
}

@usableFromInline
internal let structureHoistedProtocolAliasMessage: Swift::String =
    "[hoisted protocol alias] [API-IMPL-009]: declare the protocol hoisted as "
    + "`_XProtocol` and expose it as `X.Protocol`; the declaring module conforms "
    + "through `_XProtocol`, never through the `X.Protocol` path."

internal func structureHoistedProtocolAliasIsSelfProtocolConformance(
    extendedName: Swift::String,
    inheritedName: Swift::String
) -> Swift::Bool {
    return inheritedName == "\(extendedName).Protocol"
}

internal struct StructureHoistedProtocolAliasVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
}

extension StructureHoistedProtocolAliasVisitor {

    func matches(in tree: some SyntaxProtocol) -> [Diagnostic.Record] {
        Lint.Syntax.collect(ExtensionDeclSyntax.self, in: tree).flatMap(records)
    }

    private func records(_ node: ExtensionDeclSyntax) -> [Diagnostic.Record] {
        var matches: [Diagnostic.Record] = []
        guard
            let extendedName = structureDottedName(
                of: node.extendedType
            )
        else {
            return []
        }
        guard let inheritance = node.inheritanceClause else {
            return []
        }
        for inherited in inheritance.inheritedTypes {
            guard
                let inheritedName = structureDottedName(
                    of: inherited.type
                )
            else { continue }
            guard
                structureHoistedProtocolAliasIsSelfProtocolConformance(
                    extendedName: extendedName,
                    inheritedName: inheritedName
                )
            else { continue }
            let location = converter.location(
                for: inherited.type.positionAfterSkippingLeadingTrivia
            )
            matches.append(
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.name.id,
                        filePath: source.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "hoisted protocol alias",
                    message: structureHoistedProtocolAliasMessage
                )
            )
        }
        return matches
    }
}
