#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `test run trait`: Self {
            Self(
                "test run trait",
                statement: "a test runs in every build and environment, with neither a time limit nor `.serialized`.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "build mode",
                        "the build mode decides whether these tests run, so one of the two builds never sees them. A test runs in "
                            + "every build; an allocation count belongs in `Tests/Allocations`."
                    ),
                    .init(
                        "time limit",
                        "`.timeLimit` counts whole minutes of wall time and hides a slow test. The run's own limits stop a test that "
                            + "hangs. Remove it."
                    ),
                    .init("serialized", "`.serialized` hides state that tests share. Give each test its own value, and remove it."),
                    .init(
                        "environment",
                        "the environment decides whether this test runs, so a run that skips it still passes. A test on a real system "
                            + "goes in the owner's live test target; every other test always runs."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "`.timeLimit`, `.serialized` and environment-read `.enabled` or `.disabled` on a `@Test` or `@Suite`, and a `DEBUG` "
                        + "condition around tests; live test targets are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "time limit and serialized",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        count: 2,
                        "@Suite(.serialized) struct `Stack Tests` { @Test(.timeLimit(.minutes(1))) func `a`() {} }"
                    ),
                    .breach(
                        "switched by the environment",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "let live = ProcessInfo.processInfo.environment[\"LIVE\"] != nil\n@Test(.enabled(if: live)) func `a`() {}"
                    ),
                    .breach(
                        "switched by the build mode",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "#if !DEBUG\n@Test func `a`() {}\n#endif"
                    ),
                    .passes(
                        "platform condition",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "#if os(Linux)\n@Test func `a`() {}\n#endif"
                    ),
                    .passes(
                        "live target",
                        at: "Tests/Fixture Live Tests/Stack Tests.swift",
                        "@Suite(.serialized, .timeLimit(.minutes(1))) struct `Stack Tests` {}"
                    ),
                ]
            )
        }
    }
#endif
