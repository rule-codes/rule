import Lint
internal import SwiftSyntax

internal final class NamingModuleSelectorSpellingVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    let modules: Swift::Set<Swift::String>
    let shown: Swift::Set<Swift::String>
    var matches: [Diagnostic.Record] = []
    var periods: [Swift::Int] = []
    var periodModules: [Swift::String] = []

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        modules: Swift::Set<Swift::String>,
        shown: Swift::Set<Swift::String>
    ) {
        self.source = source
        self.severity = severity
        self.converter = converter
        self.modules = modules
        self.shown = shown
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: MemberTypeSyntax) -> SyntaxVisitorContinueKind {
        if let base = node.baseType.as(IdentifierTypeSyntax.self),
            base.moduleSelector == nil,
            base.genericArgumentClause == nil,
            modules.contains(base.name.text)
        {
            emit(at: node.positionAfterSkippingLeadingTrivia)
            periods.append(node.period.positionAfterSkippingLeadingTrivia.utf8Offset)
            periodModules.append(base.name.text)
        }
        return .visitChildren
    }

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        if let base = node.base?.as(DeclReferenceExprSyntax.self),
            base.moduleSelector == nil,
            modules.contains(base.baseName.text),
            shown.contains(base.baseName.text) || node.declName.baseName.text.first?.isUppercase != false
        {
            emit(at: node.positionAfterSkippingLeadingTrivia)
            periods.append(node.period.positionAfterSkippingLeadingTrivia.utf8Offset)
            periodModules.append(base.baseName.text)
        }
        return .visitChildren
    }

    private func emit(at position: AbsolutePosition) {
        let location = converter.location(for: position)
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "module selector spelling",
                message: namingModuleSelectorSpellingMessage
            )
        )
    }
}
