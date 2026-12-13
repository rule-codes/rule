internal import Lint
internal import SwiftSyntax

internal final class TestingFunctionNamingVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    var matches: [Diagnostic.Record] = []

    init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
        self.source = source
        self.severity = severity
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        guard functionNamingHasTestAttribute(node.attributes) else { return .visitChildren }
        if testingFunctionNamingReported(node) {
            let location = converter.location(for: node.name.positionAfterSkippingLeadingTrivia)
            matches.append(
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.name.id,
                        filePath: source.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "test function naming",
                    message: testingFunctionNamingMessage
                )
            )
        }
        return .visitChildren
    }
}
