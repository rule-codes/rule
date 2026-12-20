internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

internal struct MemoryUnsafeAssignmentGranularityVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
}

extension MemoryUnsafeAssignmentGranularityVisitor {

    func matches(in tree: some SyntaxProtocol) -> [Diagnostic.Record] {
        Lint.Syntax.collect(SequenceExprSyntax.self, in: tree).flatMap(records(in:))
    }

    private func records(in node: SequenceExprSyntax) -> [Diagnostic.Record] {
        let elements = Array(node.elements)
        var records: [Diagnostic.Record] = []
        for index in elements.indices.dropLast() where index > elements.indices.startIndex {
            guard elements[index].is(AssignmentExprSyntax.self) else { continue }
            let lhs = elements[index - 1]
            guard !lhs.is(UnsafeExprSyntax.self) else { continue }
            guard memoryUnsafeAssignmentGranularityLHSIsUnsafeDestination(lhs) else { continue }
            let rhs = elements[index + 1]
            guard rhs.is(UnsafeExprSyntax.self) else { continue }
            let location = converter.location(
                for: rhs.positionAfterSkippingLeadingTrivia
            )
            records.append(
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.name.id,
                        filePath: source.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "unsafe assignment granularity",
                    message: memoryUnsafeAssignmentGranularityMessage
                )
            )
        }
        return records
    }
}
