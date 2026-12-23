#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `capital type name`: Self {
            Self(
                "capital type name",
                statement: "a top-level type is named as a word, never in capitals.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a top-level struct, class, enum, actor or protocol of a target whose name has two or more capitals "
                        + "and no small letter; tests, nested types and typealiases are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "top-level",
                        at: "Sources/Census/API.swift",
                        count: 3,
                        "enum API {}\nstruct HTML {}\nprotocol MCP {}"
                    ),
                    .passes(
                        "nested and aliased",
                        at: "Sources/Census/Census.swift",
                        "enum Census { enum API {} }\ntypealias URL = Census.Address\nstruct Page {}"
                    ),
                ]
            )
        }
    }
#endif
