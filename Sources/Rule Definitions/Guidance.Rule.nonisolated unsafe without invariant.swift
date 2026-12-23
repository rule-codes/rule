#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `nonisolated unsafe without invariant`: Self {
            Self(
                "nonisolated unsafe without invariant",
                statement: "`nonisolated(unsafe)` declarations MUST carry an adjacent `// SAFETY:` or `// WHY:` comment citing "
                    + "the encapsulation invariant (allocated once / never mutated post-init / sync mechanism / ownership "
                    + "discipline).",
                reason: "The comment MUST immediately precede the declaration with no intervening blank line. Multi-line "
                    + "blocks are accepted with the `// SAFETY:` or `// WHY:` prefix on any line of the contiguous block "
                    + "(typically the first line); continuation lines need no prefix.",
                basis: .judgement("MEM-SAFE-025a"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `nonisolated(unsafe)` variable with no adjacent `// SAFETY:` or `// WHY:` comment",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "missing",
                        at: "Sources/Memory Core/MissingUnsafeInvariant.swift",
                        "nonisolated(unsafe) let sentinel: UnsafeMutableRawPointer = .allocate(capacity: 0)"
                    ),
                    .passes(
                        "documented",
                        at: "Sources/Memory Core/DocumentedUnsafeInvariant.swift",
                        "// SAFETY: Allocated once and never mutated.\nnonisolated(unsafe) let sentinel: UnsafeMutableRawPointer = .allocate(capacity: 0)"
                    ),
                    .passes(
                        "isolated",
                        at: "Sources/Memory Core/IsolatedValue.swift",
                        "let value: Int = 0"
                    ),
                ]
            )
        }
    }
#endif
