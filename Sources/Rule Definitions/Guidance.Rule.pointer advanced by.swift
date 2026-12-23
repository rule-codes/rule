#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `pointer advanced by`: Self {
            Self(
                "pointer advanced by",
                statement: "raw pointer arithmetic via `unsafe …advanced(by:)` is mechanism.",
                reason: "Prefer the Span family: `.span` (read the initialised region), `.mutableSpan` (mutate it in place), "
                    + "or `.withOutputSpan(addingCapacity:)` (append into the uninitialised tail) per "
                    + "[MEM-SPAN-003]/[MEM-SAFE-012]. A raw `Unsafe*Pointer` is the last resort per [MEM-SAFE-015]: when "
                    + "one is genuinely required (C / FFI, or move-out semantics `MutableSpan` cannot express), keep it "
                    + "`unsafe` and add an adjacent `// SAFETY:` or `// WHY:` justification on the enclosing statement — "
                    + "that documents the last-resort site and clears this warning. (`Strideable.advanced(by:)` for range "
                    + "/ index iteration is not pointer arithmetic and is not flagged.)",
                basis: .judgement("MEM-SPAN-003"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "an `advanced(by:)` call under `unsafe` with no `// SAFETY:` or `// WHY:` on its statement; tests, "
                        + "experiments, examples and the packages that own the vocabulary are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "unsafe",
                        at: "Sources/Memory Core/UnsafePointerAdvance.swift",
                        "func advance(_ pointer: UnsafePointer<Int>, by offset: Int) { _ = unsafe pointer.advanced(by: offset) }"
                    ),
                    .passes(
                        "strideable",
                        at: "Sources/Memory Core/StrideableAdvance.swift",
                        "func advance(_ value: Int) { _ = value.advanced(by: 1) }"
                    ),
                    .passes(
                        "test fixture",
                        at: "Tests/Memory Tests/UnsafePointerAdvance.swift",
                        "func advance(_ pointer: UnsafePointer<Int>, by offset: Int) { _ = unsafe pointer.advanced(by: offset) }"
                    ),
                ]
            )
        }
    }
#endif
