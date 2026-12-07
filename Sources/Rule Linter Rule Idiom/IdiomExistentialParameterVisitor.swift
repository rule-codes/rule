import Lint
internal import SwiftSyntax

internal final class IdiomExistentialParameterVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    let index: Lint.Source.Index
    var matches: [Diagnostic.Record] = []

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        index: Lint.Source.Index
    ) {
        self.index = index
        self.source = source
        self.severity = severity
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionParameterSyntax) -> SyntaxVisitorContinueKind {
        guard !IdiomExistentialParameterCodableWitness.matches(node, index: index) else {
            return .visitChildren
        }
        if idiomExistentialParameterIsIsolated(node.type) {
            return .visitChildren
        }
        let finder = IdiomExistentialParameterFinder(viewMode: .sourceAccurate)
        finder.walk(node.type)
        let topLevel = idiomExistentialParameterUnwrapped(node.type).is(SomeOrAnyTypeSyntax.self)
        for position in finder.positions {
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
                    identifier: "existential parameter",
                    message: topLevel ? idiomExistentialParameterMessage : idiomExistentialParameterNestedMessage
                )
            )
        }
        return .visitChildren
    }
}
