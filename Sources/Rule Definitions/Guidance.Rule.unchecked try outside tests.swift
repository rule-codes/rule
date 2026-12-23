#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unchecked try outside tests`: Self {
            Self(
                "unchecked try outside tests",
                statement: "`try!` traps on any thrown error; library and executable sources propagate the typed error instead.",
                reason: "`try!` is admitted only in tests and fixtures.",
                basis: .judgement("SOURCE-UNCHECKED-TRY"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "every `try!` in a file under `Sources/`; other files are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "source",
                        at: "Sources/Try Consumer/ForcedTry.swift",
                        "let value = try! load()"
                    ),
                    .passes(
                        "propagating",
                        at: "Sources/Try Consumer/PropagatingTry.swift",
                        "let value = try load()"
                    ),
                    .passes(
                        "test",
                        at: "Tests/Try Consumer Tests/ForcedTry.swift",
                        "let value = try! load()"
                    ),
                ]
            )
        }
    }
#endif
