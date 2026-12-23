#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `for loop in result builder`: Self {
            Self(
                "for loop in result builder",
                statement: "`for`-loop in result-builder body materializes a fresh [Element] per iteration (12-44x slower than "
                    + "imperative under SE-0289).",
                reason: "Write the sequence directly: `Builder { 0..<N }` instead of `Builder { for i in 0..<N { i } }`. If iteration "
                    + "is genuinely required, escalate to supervisor and apply `// swift-linter:disable:next for loop in result builder` "
                    + "with a `// REASON: <citation>` continuation.",
                basis: .judgement("PATTERN-063"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a closure given to a collection type of the allowlist that holds a `for` loop; a file in a `Tests` folder "
                        + "is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "array",
                        at: "Controls/ForLoopInResultBuilder.swift",
                        """
                        let values = Array<Int> {
                          for value in 0..<100 {
                            value
                          }
                        }
                        """
                    ),
                    .passes(
                        "in tests",
                        at: "Tests/Builder Tests/ForLoop.swift",
                        """
                        let values = Array<Int> {
                          for value in 0..<100 {
                            value
                          }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
