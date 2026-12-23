#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unchecked test`: Self {
            Self(
                "unchecked test",
                statement: "a test is compiled by a checked build, and what hides or disables it names the issue that ends it.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "known issue",
                        "`withKnownIssue` hides a failure without the issue that ends it. Give it the issue's link, "
                            + "`withKnownIssue(\"https://github.com/<owner>/<name>/issues/<number>\")`, or mend the fault."
                    ),
                    .init(
                        "uncompiled",
                        "no checked build compiles the test `‹name›`: it is under ‹conditions›, which none of the checked builds meets "
                            + "(Linux, macOS and Windows with every trait on, and Linux with the default traits only). Move the test out of "
                            + "the condition, or make the condition one that a checked build meets."
                    ),
                    .init(
                        "disabled test",
                        "the test `‹name›` is disabled without the issue that ends it. Name the issue with "
                            + "`.bug(\"https://github.com/<owner>/<name>/issues/<number>\")` beside the condition that disables it, or "
                            + "remove the test."
                    ),
                    .init(
                        "disabled suite",
                        "the suite `‹name›` is disabled without the issue that ends it, and none of its tests runs. Name the issue "
                            + "with `.bug(\"https://github.com/<owner>/<name>/issues/<number>\")` beside the condition that disables it, or "
                            + "remove the suite."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "under `Tests/`, a test that no checked build compiles, a test or suite disabled without an issue link and a "
                        + "`withKnownIssue` without one; an upstream package and fixtures are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "under an Apple device platform",
                        at: "Tests/Fixture Tests/Fixture Tests.swift",
                        "#if os(iOS)\n@Test func `fixture`() {}\n#endif"
                    ),
                    .passes(
                        "under a checked platform",
                        at: "Tests/Fixture Tests/Fixture Tests.swift",
                        "#if os(macOS)\n@Test func `fixture`() {}\n#endif"
                    ),
                    .breach(
                        "disabled without an issue",
                        at: "Tests/Fixture Tests/Fixture Tests.swift",
                        "@Test(.disabled(\"flaky\")) func `fixture`() {}"
                    ),
                    .passes(
                        "disabled with its issue",
                        at: "Tests/Fixture Tests/Fixture Tests.swift",
                        "@Test(.disabled(\"flaky\"), .bug(\"https://github.com/rule-codes/rule/issues/1\")) func `fixture`() {}"
                    ),
                    .breach(
                        "disabled with a bug that is no issue link",
                        at: "Tests/Fixture Tests/Fixture Tests.swift",
                        "@Test(.disabled(\"flaky\"), .bug(id: 1)) func `fixture`() {}"
                    ),
                    .breach(
                        "known issue without a link",
                        at: "Tests/Fixture Tests/Fixture Tests.swift",
                        "@Test func `fixture`() { withKnownIssue(\"flaky\") { #expect(value == 1) } }"
                    ),
                    .passes(
                        "known issue with its link",
                        at: "Tests/Fixture Tests/Fixture Tests.swift",
                        "@Test func `fixture`() {\n    withKnownIssue(\"https://github.com/rule-codes/rule/issues/1\") { #expect(value "
                            + "== 1) }\n}"
                    ),
                    .passes(
                        "outside tests",
                        at: "Sources/Fixture/Fixture.swift",
                        "#if os(iOS)\n@Test func `fixture`() {}\n#endif"
                    ),
                ]
            )
        }
    }
#endif
