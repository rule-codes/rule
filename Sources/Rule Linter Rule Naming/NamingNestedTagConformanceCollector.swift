internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

internal enum NamingNestedTagConformanceCollector {}

extension NamingNestedTagConformanceCollector {
    static func typesWithConformance(in tree: SourceFileSyntax) -> Swift::Set<Swift::String> {
        Swift::Set(
            Lint.Syntax.collect(
                ExtensionDeclSyntax.self,
                in: tree,
                where: { nestedTagConformsBeyondMarkers(inheritance: $0.inheritanceClause) }
            )
            .map { $0.extendedType.trimmedDescription }
        )
    }
}
