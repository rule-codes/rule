#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `benchmark timed required`: Self {
            Self(
                "benchmark timed required",
                statement: "`@Test` functions inside a `Performance` suite MUST carry the `.timed()` trait.",
                reason: "Without it, the performance test runs once with no measurement structure. Where the .timed() stack is unreachable "
                    + "(L1-isolated trees), the sanctioned executable-variant instrument applies — measure in the nested Benchmarks/ "
                    + "package and mark this suite with a `[BENCH-003]` variant citation comment to exempt it.",
                basis: .judgement("BENCH-003"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "each `@Test` function inside a `Performance` struct or extension without `.timed()`; a suite or test whose "
                        + "comment cites `[BENCH-003]` is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "without timed",
                        at: "Sources/X/Test.swift",
                        "@Suite(.serialized) struct Performance {\n    @Test\n    func `runs fast`() {}\n}"
                    ),
                    .passes(
                        "with timed",
                        at: "Sources/X/Test.swift",
                        "@Suite(.serialized) struct Performance {\n    @Test(.timed())\n    func `runs fast`() {}\n}"
                    ),
                ]
            )
        }
    }
#endif
