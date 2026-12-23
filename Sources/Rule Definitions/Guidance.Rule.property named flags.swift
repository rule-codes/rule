#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `property named flags`: Self {
            Self(
                "property named flags",
                statement: "an `OptionSet` type named with the `Flags` suffix uses C-speak.",
                reason: "The rule.codes convention is `.Options` (e.g., `File.Open.Options`, `Walk.Options`).",
                basis: .judgement("API-NAME-011"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "every struct that conforms to `OptionSet` and has a name ending in `Flags`; other types are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "option set",
                        at: "Sources/Naming Core/FlagsOptionSet.swift",
                        "struct OpenFlags: OptionSet { let rawValue: Int }"
                    ),
                    .passes(
                        "options convention",
                        at: "Sources/Naming Core/OptionsOptionSet.swift",
                        "struct OpenOptions: OptionSet { let rawValue: Int }"
                    ),
                    .passes(
                        "non option set",
                        at: "Sources/Naming Core/NonOptionSet.swift",
                        "struct DebugFlags { var verbose: Bool }"
                    ),
                ]
            )
        }
    }
#endif
