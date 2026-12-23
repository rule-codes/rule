#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `suite per file`: Self {
            Self(
                "suite per file",
                statement: "a test file holds one suite, at top level and named like the file.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "named otherwise",
                        "a test file holds one suite, at top level and named like the file: `@Suite struct \\`‹stem›\\``. `‹suite›` is "
                            + "named otherwise."
                    ),
                    .init(
                        "nested",
                        "a test file holds one suite, at top level and named like the file: `@Suite struct \\`‹stem›\\``. `‹suite›` is "
                            + "nested; put its tests in that one suite."
                    ),
                    .init(
                        "no suite",
                        "this test is in no suite of its file. Put it in the file's one top-level suite, `@Suite struct \\`‹stem›\\``."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "the suites and tests of a test file against the file's name; a file with neither is passed over",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "top-level suite named like the file",
                        at: "Tests/Fixture Tests/Stack+Equatable Tests.swift",
                        "@Suite struct `Stack+Equatable Tests` {\n    @Test func `equal`() { #expect(Stack() == Stack()) }\n}"
                    ),
                    .passes(
                        "extension of the one suite",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "@Suite struct `Stack Tests` {}\nextension `Stack Tests` { @Test func `empty`() {} }"
                    ),
                    .passes(
                        "helpers only",
                        at: "Tests/Fixture Tests/Log.swift",
                        "struct Log { var lines: [String] = [] }"
                    ),
                    .breach(
                        "category suites",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        count: 2,
                        "@Suite struct `Stack Tests` { @Suite struct Unit {}; @Suite struct `Edge Case` {} }"
                    ),
                    .breach(
                        "suite nested in the type",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "extension Stack { @Suite struct Test { @Test func `empty`() {} } }"
                    ),
                    .breach(
                        "suite named unlike the file",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "@Suite struct `Heap Tests` { @Test func `empty`() {} }"
                    ),
                    .breach(
                        "test outside a suite",
                        at: "Tests/Fixture Tests/Stack Tests.swift",
                        "@Test func `empty`() {}"
                    ),
                    .passes(
                        "allocation counts",
                        at: "Tests/Allocations/Fixture/Allocations+Stack Tests.swift",
                        "extension Allocations { @Test func `Stack.push`() {} }"
                    ),
                ]
            )
        }
    }
#endif
