#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `diagnostic message format`: Self {
            Self(
                "diagnostic message format",
                statement: "`static let message` does not follow the educational-diagnostic format `[<rule_id>] <citation>: "
                    + "<description>`.",
                reason: "The leading bracket carries the rule id (snake_case or kebab-case), the citation is a skill rule ID "
                    + "(`[API-ERR-001]`), a feedback-memory filename (`feedback_no_try_optional`) or a research-doc path "
                    + "(`Research/typed-throws-rationale.md`), and a `: ` separates the citation from the description.",
                basis: .judgement("API-NAME-009"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "every `static let message` built from string literals in a file `Sources/…/Lint.Rule.<Area>.<Name>.swift`; "
                        + "other files and other values are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "malformed",
                        at: "Sources/Controls/Lint.Rule.Demo.Example.swift",
                        "enum Demo { static let message = \"prefer typed throws\" }"
                    ),
                    .passes(
                        "conforming",
                        at: "Sources/Controls/Lint.Rule.Demo.Example.swift",
                        "enum Demo { static let message = \"[try_optional] "
                            + "[API-ERR-001]: prefer typed throws\" }"
                    ),
                    .passes(
                        "helper scope",
                        at: "Sources/Controls/Helper.swift",
                        "enum Demo { static let message = \"prefer typed throws\" }"
                    ),
                ]
            )
        }
    }
#endif
