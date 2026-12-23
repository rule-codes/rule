#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `suite categories`: Self {
            Self(
                "suite categories",
                statement: "top-level `@Suite struct` MUST contain all three canonical sub-suites declared via nested `@Suite "
                    + "struct (Unit | \\`Edge Case\\` | Integration)`.",
                reason: "Fixed categories enable cross-package grep-ability per `[TEST-005]`. Performance benchmarking is "
                    + "OUT of the test-framework scope — done via separate benchmark packages per the `benchmark` skill. A "
                    + "`Performance` sub-suite may still exist (rule won't fire on extras) but is no longer required.",
                basis: .judgement("TEST-005"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "each top-level struct marked `@Suite` and the suites nested in its body; a suite nested in a type "
                        + "is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "missing",
                        at: "Sources/Framework Core/MissingCategories.swift",
                        "@Suite struct Example {}"
                    ),
                    .passes(
                        "canonical",
                        at: "Sources/Framework Core/CanonicalCategories.swift",
                        "@Suite struct Example { @Suite struct Unit {}; @Suite struct `Edge Case` {}; @Suite struct Integration {} }"
                    ),
                    .passes(
                        "nested nominal",
                        at: "Sources/Framework Core/NestedNominal.swift",
                        "enum Host { @Suite struct Example {} }"
                    ),
                ]
            )
        }
    }
#endif
