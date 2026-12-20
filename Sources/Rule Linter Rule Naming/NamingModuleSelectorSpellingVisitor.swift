import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

internal struct NamingModuleSelectorSpellingVisitor {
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
        shown: Swift::Set<Swift::String>,
        tree: SourceFileSyntax
    ) {
        self.source = source
        self.severity = severity
        self.converter = converter
        self.modules = modules
        self.shown = shown
        Lint.Syntax.walk(in: tree) { node in
            if let found = spelling(node) {
                emit(at: found.position)
                periods.append(found.period)
                periodModules.append(found.module)
            }
            return .visitChildren
        }
    }
}

extension NamingModuleSelectorSpellingVisitor {
    private func spelling(
        _ node: Syntax
    ) -> (position: AbsolutePosition, period: Swift::Int, module: Swift::String)? {
        if let node = node.as(MemberTypeSyntax.self) {
            guard let base = node.baseType.as(IdentifierTypeSyntax.self),
                base.moduleSelector == nil,
                base.genericArgumentClause == nil,
                modules.contains(base.name.text)
            else { return nil }
            return (
                node.positionAfterSkippingLeadingTrivia,
                node.period.positionAfterSkippingLeadingTrivia.utf8Offset,
                base.name.text
            )
        }
        if let node = node.as(MemberAccessExprSyntax.self) {
            guard let base = node.base?.as(DeclReferenceExprSyntax.self),
                base.moduleSelector == nil,
                modules.contains(base.baseName.text),
                shown.contains(base.baseName.text) || node.declName.baseName.text.first?.isUppercase != false
            else { return nil }
            return (
                node.positionAfterSkippingLeadingTrivia,
                node.period.positionAfterSkippingLeadingTrivia.utf8Offset,
                base.baseName.text
            )
        }
        return nil
    }

    private mutating func emit(at position: AbsolutePosition) {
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
