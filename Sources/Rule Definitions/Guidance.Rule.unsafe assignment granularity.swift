#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unsafe assignment granularity`: Self {
            Self(
                "unsafe assignment granularity",
                statement: "An assignment to an unsafe destination is marked `unsafe` as a whole, not on its right side alone.",
                reason: "Each unsafe operation requires its own `unsafe` acknowledgment.",
                basis: .judgement("PATTERN-005b"),
                fix: nil,
                cases: [
                    Case(
                        "uncovered destination",
                        citing: ["PATTERN-005b", "MEM-SAFE-002"],
                        "`<lvalue> = unsafe <expr>` marks only the RHS as unsafe, and `<lvalue>` is itself an unsafe destination "
                            + "(a `.pointee` store, a pointer subscript, or an already `unsafe`-marked sub-expression) — the "
                            + "assignment to `<lvalue>` is uncovered. Wrap the entire expression: `unsafe (<lvalue> = <expr>)`. "
                            + "Each unsafe operation requires its own `unsafe` acknowledgment; expression granularity."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "an assignment whose right side alone is marked `unsafe` while its left side reaches `pointee`, a pointer "
                        + "subscript or an `unsafe` part",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "rhs only",
                        at: "Sources/Memory Core/UnsafeAssignmentRHS.swift",
                        "func store() { pointer.pointee = unsafe other.pointee }"
                    ),
                    .passes(
                        "whole expression",
                        at: "Sources/Memory Core/UnsafeAssignmentWhole.swift",
                        "func store() { unsafe (pointer.pointee = other.pointee) }"
                    ),
                    .passes(
                        "safe destination",
                        at: "Sources/Memory Core/UnsafeLoad.swift",
                        "func load() { count = unsafe pointer.pointee }"
                    ),
                ]
            )
        }
    }
#endif
