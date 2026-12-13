internal import Lint
internal import SwiftSyntax

internal final class PlatformLayerImportVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    var matches: [Diagnostic.Record] = []
    let exempt: Swift::Set<Swift::String>
    private var reportedModules: Swift::Set<Swift::String> = []

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        exempt: Swift::Set<Swift::String>
    ) {
        self.source = source
        self.severity = severity
        self.converter = converter
        self.exempt = exempt
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
        let pathText = node.path.trimmedDescription
        let firstComponent = pathText.split(separator: ".").first.map(Swift::String.init) ?? pathText
        guard platformLayerImportForbiddenModules[firstComponent] != nil,
            !exempt.contains(firstComponent)
        else {
            return .visitChildren
        }
        guard !reportedModules.contains(firstComponent) else {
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
}
