#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `preconcurrency import`: Self {
            Self(
                "preconcurrency import",
                statement: "a product imports every module as it is, never with `@preconcurrency`.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a top-level import with `@preconcurrency`",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "in a product",
                        at: "Sources/Census Camera/Camera.swift",
                        "@preconcurrency import AVFoundation\nimport Census"
                    ),
                    .passes(
                        "plain imports",
                        at: "Sources/Census Camera/Camera.swift",
                        "import AVFoundation\nimport Census"
                    ),
                ]
            )
        }
    }
#endif
