#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `zero or one literal`: Self {
            Self(
                "zero or one literal",
                statement: "`Cardinal(0)` / `Cardinal(1)` constructor calls with literal `0` or `1` bypass the typed-system "
                    + "literal discipline.",
                reason: "Use the canonical accessors `.zero` / `.one` instead. If this site is the typed-system bottom-out, "
                    + "escalate to supervisor and apply `// swift-linter:disable:next zero or one literal` with a `// "
                    + "REASON: <citation>` continuation.",
                basis: .judgement("INFRA-101"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `Cardinal` construction from the one unlabeled literal 0 or 1; a source of the package that owns "
                        + "`Cardinal` is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "cardinal zero",
                        at: "Sources/Cardinal Consumer/CardinalZero.swift",
                        "let value = Cardinal(0)"
                    ),
                    .passes(
                        "cardinal two",
                        at: "Sources/Cardinal Consumer/CardinalTwo.swift",
                        "let value = Cardinal(2)"
                    ),
                    .passes(
                        "other type",
                        at: "Sources/Cardinal Consumer/OrdinalOne.swift",
                        "let value = Ordinal(1)"
                    ),
                ]
            )
        }
    }
#endif
