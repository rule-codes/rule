#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `tag suffix`: Self {
            Self(
                "tag suffix",
                statement: "phantom-type tags MUST use the concept name directly (`enum Cardinal {}`, `struct Millimeter {}`), "
                    + "never a `Tag` suffix.",
                reason: nil,
                basis: .judgement("API-NAME-010"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a struct without stored instance properties, or an enum without cases, whose name ends in `Tag`; a type named "
                        + "`Tag` is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "phantom type",
                        at: "Sources/Naming Core/PhantomTag.swift",
                        "struct CardinalTag {}"
                    ),
                    .passes(
                        "concept name",
                        at: "Sources/Naming Core/ConceptName.swift",
                        "struct Cardinal {}"
                    ),
                    .passes(
                        "data type",
                        at: "Sources/Naming Core/DataType.swift",
                        "struct XMLTag { let name: String }"
                    ),
                ]
            )
        }
    }
#endif
