#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unknown default`: Self {
            Self(
                "unknown default",
                statement: "handle new enum cases explicitly instead of adding `@unknown default` — the compile-time "
                    + "missed-case signal is the asset, and `@unknown default` trades it for a runtime fallthrough.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "an `@unknown default` in a switch whose matched cases are all declared by enums of the same file; a switch "
                        + "over another enum is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "annotated",
                        at: "Sources/Idiom Core/UnknownDefault.swift",
                        "enum Value { case byte, other }\nfunc classify(value: Value) { switch value { case .byte: break; @unknown "
                            + "default: break } }"
                    ),
                    .passes(
                        "over a foreign enum",
                        at: "Sources/Idiom Core/ForeignUnknownDefault.swift",
                        "func classify(value: FloatingPointClassification) { switch value { case .signalingNaN: break; @unknown "
                            + "default: break } }"
                    ),
                    .passes(
                        "explicit cases",
                        at: "Sources/Idiom Core/ExplicitCases.swift",
                        "func classify(value: Value) { switch value { case .byte: break; case .other: break } }"
                    ),
                    .passes(
                        "plain",
                        at: "Sources/Idiom Core/PlainDefault.swift",
                        "func classify(value: Value) { switch value { case .byte: break; default: break } }"
                    ),
                ]
            )
        }
    }
#endif
