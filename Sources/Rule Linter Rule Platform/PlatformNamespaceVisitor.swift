internal import Lint
internal import SwiftSyntax

internal final class PlatformNamespaceVisitor: SyntaxVisitor {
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

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        if node.declName.baseName.text == "Kernel",
            let base = node.base?.as(DeclReferenceExprSyntax.self),
            platformNamespaceRoots.contains(base.baseName.text)
        {
            flag(base.baseName.text, at: Syntax(base))
        }
        return .visitChildren
    }

    override func visit(_ node: MemberTypeSyntax) -> SyntaxVisitorContinueKind {
        if node.name.text == "Kernel",
            let base = node.baseType.as(IdentifierTypeSyntax.self),
            platformNamespaceRoots.contains(base.name.text)
        {
            flag(base.name.text, at: Syntax(base))
        }
        return .visitChildren
    }

    private func flag(_ root: Swift::String, at node: Syntax) {
        let location = converter.location(for: node.positionAfterSkippingLeadingTrivia)
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "platform namespace",
                message: "[platform namespace]: only platform code names a platform namespace. `\(root).Kernel` "
                    + "is named in a repository that is neither a platform package nor the holder of the role "
                    + "kernel; write `Kernel`, also inside `#if os(...)`. Where `Kernel` lacks the call, add it to "
                    + "the kernel package."
            )
        )
    }
}
