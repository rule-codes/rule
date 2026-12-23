#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `hoisted name underscore`: Self {
            Self(
                "hoisted name underscore",
                statement: "a hoisted name joins its words.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "underscore",
                        "the hoisted name `‹name›` has an underscore after its two leading ones. A hoisted name joins its words: "
                            + "`‹joined›`."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "the names of structs, classes, enums, actors, protocols and typealiases that start with two underscores and "
                        + "have another one; other declarations are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "inside",
                        at: "Sources/Hoisted Core/Scalar.swift",
                        "public protocol __Magnitude_Scalar {}"
                    ),
                    .passes(
                        "joined",
                        at: "Sources/Hoisted Core/Joined.swift",
                        "public protocol __MagnitudeScalar {}\npublic struct __BufferPosition {}"
                    ),
                    .passes(
                        "not hoisted",
                        at: "Sources/Hoisted Core/Other.swift",
                        "struct _Storage_Box {}\nlet __value_cache = 0"
                    ),
                ]
            )
        }
    }
#endif
