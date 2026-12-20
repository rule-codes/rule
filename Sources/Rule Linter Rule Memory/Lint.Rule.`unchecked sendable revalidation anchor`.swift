public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `unchecked sendable revalidation anchor` = Lint.Rule(
        id: "unchecked sendable revalidation anchor",
        default: .warning,
        controls: [
            .init(
                id: "unchecked sendable revalidation anchor incomplete",
                source: "// WHY: Category D — compiler workaround.\nextension Container: @unchecked Sendable {}",
                path: "Sources/Memory Core/IncompleteRevalidationAnchor.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "unchecked sendable revalidation anchor complete",
                source: "// WHY: Category D — compiler workaround.\n// WHEN TO REMOVE: When structural inference lands.\n// TRACKING: issue-1.\nextension Container: @unchecked Sendable {}",
                path: "Sources/Memory Core/CompleteRevalidationAnchor.swift",
                expectation: .clean
            ),
            .init(
                id: "unchecked sendable revalidation anchor semantic",
                source: "// Callers externally synchronize access.\nextension Container: @unchecked Sendable {}",
                path: "Sources/Memory Core/SemanticSendable.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = MemoryUncheckedSendableRevalidationAnchorVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            )
            visitor.walk(source.tree)
            return visitor.matches
        }
    )
}

@usableFromInline
internal let memoryUncheckedSendableRevalidationAnchorMessage: Swift::String =
    "[unchecked sendable revalidation anchor] [MEM-SEND-006]: "
    + "`@unchecked Sendable` whose justification cites a compiler limitation "
    + "MUST carry a revalidation anchor in the declaration's leading trivia. "
    + "Required markers: `WHY:` (the limitation), `WHEN TO REMOVE:` (the "
    + "toolchain / compiler-fix trigger), `TRACKING:` (the experiment path or "
    + "issue link). Without these, the justification ages into folklore as "
    + "compilers fix the underlying limitation. If the conformance is NOT "
    + "compiler-limitation-justified, drop the limitation-citing language from "
    + "the comment block — this rule fires only when limitation indicators "
    + "(`compiler`, `until Swift`, `Sendable workaround`, `Category D`, "
    + "`@_rawLayout`, `WORKAROUND`) are present in the declaration's full "
    + "leading trivia (not just the line immediately above it)."
