internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

internal enum PlatformLayerImport {}

extension PlatformLayerImport {
    internal static func matches(
        in tree: SourceFileSyntax,
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        exempt: Swift::Set<Swift::String>
    ) -> [Diagnostic.Record] {
        var matches: [Diagnostic.Record] = []
        var reportedModules: Swift::Set<Swift::String> = []
        Lint.Syntax.walk(in: tree) { node in
            guard let node = node.as(ImportDeclSyntax.self) else { return .visitChildren }
            let pathText = node.path.trimmedDescription
            let firstComponent = pathText.split(separator: ".").first.map(Swift::String.init) ?? pathText
            guard platformLayerImportForbiddenModules[firstComponent] != nil,
                !exempt.contains(firstComponent),
                !reportedModules.contains(firstComponent)
            else {
                return .visitChildren
            }
            reportedModules.insert(firstComponent)
            let location = converter.location(for: node.path.positionAfterSkippingLeadingTrivia)
            matches.append(
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.name.id,
                        filePath: source.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "platform layer import",
                    message: platformLayerImportMessage
                )
            )
            return .visitChildren
        }
        return matches
    }
}
