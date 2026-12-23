#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unfailing test`: Self {
            Self(
                "unfailing test",
                statement: "A test expects a known answer with `#expect`, or calls a law.",
                reason: "A test that holds no expectation that can fail passes whatever the code does.",
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "no expectation",
                        "the test `‹name›` holds no expectation that can fail. Expect a known answer with `#expect`, or call a law."
                    ),
                    .init(
                        "trivial",
                        "the test `‹name›` holds no expectation that can fail: it compares a literal, or a value with itself. Expect a "
                            + "known answer with `#expect`, or call a law."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "a `@Test` function of a test file that reaches no expectation that can fail, itself or through the helpers of the "
                        + "file and of `Tests/`",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "without an expectation",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "@Test func `runs`() { _ = Stack() }"
                    ),
                    .breach(
                        "literal and itself",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        count: 2,
                        "@Test func `a`() { #expect(true) }\n@Test func `b`() { #expect(stack == stack) }"
                    ),
                    .passes(
                        "known answer",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "@Test func `empty`() { #expect(Stack().count == 0) }"
                    ),
                    .passes(
                        "helper that expects",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "func hold(_ stack: Stack) { #expect(stack.count == 0) }\n@Test func `empty`() { hold(Stack()) }"
                    ),
                    .passes(
                        "law call",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "@Test func `laws`() async { await Stack.Laws.hold(for: Stack()) }"
                    ),
                ]
            )
        }
    }
#endif
