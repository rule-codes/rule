#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `tagged unchecked with typed alternative`: Self {
            Self(
                "tagged unchecked with typed alternative",
                statement: "`Tagged<…>(_unchecked: …)` bypasses tagged' typed-init alternatives (ExpressibleBy*Literal "
                    + "conformances in the Standard Library Integration target).",
                reason: "Prefer a literal-typed init when the underlying type's literal protocol fits; reach for "
                    + "`_unchecked` only when the underlying value is already validated upstream and a typed init is "
                    + "genuinely unavailable.",
                basis: .judgement("CONV-015"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `Tagged` call with a literal `_unchecked:` argument; calls inside `map`, `retag` and `@Test` functions "
                        + "are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "unchecked construction",
                        at: "Sources/Raw Value Core/UncheckedConstruction.swift",
                        "let value = Tagged<Tag, Int>(_unchecked: 42)"
                    ),
                    .passes(
                        "computed value",
                        at: "Sources/Raw Value Core/ComputedConstruction.swift",
                        "let value = Tagged<Tag, Int>(_unchecked: count + 1)"
                    ),
                    .passes(
                        "literal construction",
                        at: "Sources/Raw Value Core/LiteralConstruction.swift",
                        "let value: Tagged<Tag, Int> = 42"
                    ),
                    .passes(
                        "test boundary",
                        at: "Tests/Raw Value Tests/UncheckedConstruction.swift",
                        "@Test func construction() { _ = Tagged<Tag, Int>(_unchecked: 42) }"
                    ),
                ]
            )
        }
    }
#endif
