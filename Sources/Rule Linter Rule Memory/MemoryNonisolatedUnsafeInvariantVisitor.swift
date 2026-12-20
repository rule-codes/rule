public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `nonisolated unsafe without invariant` = Lint.Rule(
        id: "nonisolated unsafe without invariant",
        default: .warning,
        controls: [
            .init(
                id: "nonisolated unsafe without invariant missing",
                source: "nonisolated(unsafe) let sentinel: UnsafeMutableRawPointer = .allocate(capacity: 0)",
                path: "Sources/Memory Core/MissingUnsafeInvariant.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "nonisolated unsafe without invariant documented",
                source: "// SAFETY: Allocated once and never mutated.\nnonisolated(unsafe) let sentinel: UnsafeMutableRawPointer = .allocate(capacity: 0)",
                path: "Sources/Memory Core/DocumentedUnsafeInvariant.swift",
                expectation: .clean
            ),
            .init(
                id: "nonisolated unsafe without invariant isolated",
                source: "let value: Int = 0",
                path: "Sources/Memory Core/IsolatedValue.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = MemoryNonisolatedUnsafeInvariantVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            )
            return visitor.matches(in: source.tree)
        }
    )
}

@usableFromInline
internal let memoryNonisolatedUnsafeInvariantMessage: Swift::String =
    "[nonisolated unsafe without invariant] [MEM-SAFE-025a]: `nonisolated(unsafe)` "
    + "declarations MUST carry an adjacent `// SAFETY:` or `// WHY:` comment "
    + "citing the encapsulation invariant (allocated once / never mutated post-init / "
    + "sync mechanism / ownership discipline). The comment MUST immediately precede "
    + "the declaration with no intervening blank line. Multi-line blocks are accepted "
    + "with the `// SAFETY:` or `// WHY:` prefix on any line of the contiguous block "
    + "(typically the first line); continuation lines need no prefix."

internal struct MemoryNonisolatedUnsafeInvariantVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
}

extension MemoryNonisolatedUnsafeInvariantVisitor {

    func matches(in tree: some SyntaxProtocol) -> [Diagnostic.Record] {
        Lint.Syntax.collect(
            VariableDeclSyntax.self,
            in: tree,
            where: { node in
                hasNonisolatedUnsafe(node.modifiers) && !hasAdjacentInvariantComment(node.leadingTrivia)
            }
        )
        .map { node in
            let location = converter.location(
                for: node.bindingSpecifier.positionAfterSkippingLeadingTrivia
            )
            return Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "nonisolated unsafe without invariant",
                message: memoryNonisolatedUnsafeInvariantMessage
            )
        }
    }

    private func hasNonisolatedUnsafe(_ modifiers: DeclModifierListSyntax) -> Bool {
        modifiers.contains { modifier in
            modifier.name.tokenKind == .keyword(.nonisolated) && modifier.detail?.detail.text == "unsafe"
        }
    }

    private func hasAdjacentInvariantComment(_ trivia: Trivia) -> Bool {
        memoryTriviaHasAdjacentComment(trivia) { body in
            body.hasPrefix("SAFETY:") || body.hasPrefix("WHY:")
        }
    }
}
