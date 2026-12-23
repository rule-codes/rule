#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `suppression reason required`: Self {
            Self(
                "suppression reason required",
                statement: "every `swift-linter:disable:next` or `swift-linter:disable:line` directive must have an immediately associated `// "
                    + "REASON:` continuation with non-whitespace prose.",
                reason: nil,
                basis: .judgement("LINT-SUPPRESS-002"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `swift-linter:disable:next` or `:line` comment that names a rule, and the line that follows it",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "missing reason",
                        at: "Controls/SuppressionReasonRequired.swift",
                        """
                        // swift-linter:disable:next malformed suppression directive
                        let value = compute()
                        """
                    ),
                    .passes(
                        "reason given",
                        at: "Controls/SuppressionReasonGiven.swift",
                        """
                        // swift-linter:disable:next malformed suppression directive
                        // REASON: the directive below is the subject of this file.
                        let value = compute()
                        """
                    ),
                ]
            )
        }
    }
#endif
