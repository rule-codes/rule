internal import Lint
internal import SwiftSyntax

internal final class NamingNestedTagConformanceCollector: SyntaxVisitor {
    var typesWithConformance: Swift::Set<Swift::String> = []

    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
        if nestedTagConformsBeyondMarkers(inheritance: node.inheritanceClause) {
            typesWithConformance.insert(node.extendedType.trimmedDescription)
        }
        return .visitChildren
    }
}
