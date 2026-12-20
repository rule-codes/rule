internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

internal func idiomSequenceForEachRecords(
    _ source: borrowing Lint.Source.Parsed,
    _ severity: Diagnostic.Severity
) -> [Diagnostic.Record] {
    Lint.Syntax.collect(CodeBlockItemSyntax.self, in: source.tree).compactMap { node in
        guard case .expr(let expression) = node.item, Idiom.ForEach.loop(for: expression) != nil else {
            return nil
        }
        return source.record(
            at: expression,
            severity: severity,
            identifier: "standard sequence forEach",
            message: idiomSequenceForEachMessage
        )
    }
}
