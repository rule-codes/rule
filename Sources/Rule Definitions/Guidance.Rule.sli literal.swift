#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `sli literal`: Self {
            Self(
                "sli literal",
                statement: "verbose compile-time-constant `Index`/`Tagged` construction wraps an integer literal in "
                    + "`Ordinal(UInt(…))`.",
                reason: "The tagged SLI carve-out (`Tagged: ExpressibleByIntegerLiteral`) makes literals infer — write the "
                    + "bare integer literal (e.g. `slab[0]`). Keep the explicit `Index<Element>(Ordinal(UInt(x)))` "
                    + "construction only for runtime values (identifiers, member accesses, call results).",
                basis: .judgement("IDX-019"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "`Index` or `Tagged` built from `Ordinal(UInt(…))` around an integer literal; a runtime value is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "Index literal",
                        at: "Sources/Idiom Core/IndexLiteral.swift",
                        "func read(slab: Slab) { _ = slab[Index<Int>(Ordinal(UInt(0)))] }"
                    ),
                    .passes(
                        "bare literal",
                        at: "Sources/Idiom Core/BareLiteral.swift",
                        "func read(slab: Slab) { _ = slab[0] }"
                    ),
                    .passes(
                        "runtime",
                        at: "Sources/Idiom Core/RuntimeIndex.swift",
                        "func read(slot: UInt) { _ = Index<Int>(Ordinal(UInt(slot))) }"
                    ),
                ]
            )
        }
    }
#endif
