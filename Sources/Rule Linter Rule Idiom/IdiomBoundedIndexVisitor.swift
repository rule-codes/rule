import Lint
internal import SwiftSyntax

internal final class IdiomBoundedIndexVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    var matches: [Diagnostic.Record] = []
    var valueGenericDepth: Swift::Int = 0
    let valueGenericTypes: Swift::Set<Swift::String>

    init(
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter,
        valueGenericTypes: Swift::Set<Swift::String>
    ) {
        self.source = source
        self.severity = severity
        self.converter = converter
        self.valueGenericTypes = valueGenericTypes
        super.init(viewMode: .sourceAccurate)
    }

    private func extendsValueGenericType(_ node: ExtensionDeclSyntax) -> Swift::Bool {
        idiomTypeNames(of: node.extendedType).contains(where: valueGenericTypes.contains)
    }

    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
        if extendsValueGenericType(node) { valueGenericDepth += 1 }
        return .visitChildren
    }

    override func visitPost(_ node: ExtensionDeclSyntax) {
        if extendsValueGenericType(node) { valueGenericDepth -= 1 }
    }

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        if idiomHasValueGenericParameter(node.genericParameterClause) { valueGenericDepth += 1 }
        return .visitChildren
    }
    override func visitPost(_ node: StructDeclSyntax) {
        if idiomHasValueGenericParameter(node.genericParameterClause) { valueGenericDepth -= 1 }
    }

    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        if idiomHasValueGenericParameter(node.genericParameterClause) { valueGenericDepth += 1 }
        return .visitChildren
    }
    override func visitPost(_ node: ClassDeclSyntax) {
        if idiomHasValueGenericParameter(node.genericParameterClause) { valueGenericDepth -= 1 }
    }

    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
        if idiomHasValueGenericParameter(node.genericParameterClause) { valueGenericDepth += 1 }
        return .visitChildren
    }
    override func visitPost(_ node: ActorDeclSyntax) {
        if idiomHasValueGenericParameter(node.genericParameterClause) { valueGenericDepth -= 1 }
    }

    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        if idiomHasValueGenericParameter(node.genericParameterClause) { valueGenericDepth += 1 }
        return .visitChildren
    }
    override func visitPost(_ node: EnumDeclSyntax) {
        if idiomHasValueGenericParameter(node.genericParameterClause) { valueGenericDepth -= 1 }
    }

    override func visit(_ node: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind {
        guard valueGenericDepth > 0 else { return .visitChildren }
        for parameter in node.parameterClause.parameters {
            guard idiomIsRawIntType(parameter.type) else { continue }
            let location = converter.location(
                for: parameter.firstName.positionAfterSkippingLeadingTrivia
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
                    identifier: "bounded index static capacity",
                    message: idiomBoundedIndexMessage
                )
            )
        }
        return .visitChildren
    }
}
