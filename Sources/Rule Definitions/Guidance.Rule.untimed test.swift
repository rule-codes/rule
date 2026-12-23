#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `untimed test`: Self {
            Self(
                "untimed test",
                statement: "A test that can hang has a time limit, on its `@Test` or on an enclosing `@Suite`.",
                reason: "Without one a deadlock in it, or an awaited task that never finishes, hangs the run until the runner stops it.",
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "no time limit",
                        "the test `‹name›` ‹signal› and has no time limit, so a deadlock in it, or an awaited task that never "
                            + "finishes, hangs the run until the runner stops it. Add `.timeLimit(.minutes(1))` to its `@Test`, or to an "
                            + "enclosing `@Suite` in this file."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "a `@Test` under `Tests/` that is `async` or reaches I/O or waiting, with no time limit of its own or of a suite in "
                        + "the file; an upstream package, fixtures and a file that keeps the one-suite form are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "socket without a limit",
                        at: "Tests/Fixture Tests/Fixture Tests.swift",
                        "@Test func `echoes`() async throws {\n    let listener = try await Socket.TCP.Listener.bind(port: 0)\n}"
                    ),
                    .passes(
                        "socket with its own limit",
                        at: "Tests/Fixture Tests/Fixture Tests.swift",
                        "@Test(.timeLimit(.minutes(1))) func `echoes`() async throws {\n"
                            + "    let listener = try await Socket.TCP.Listener.bind(port: 0)\n}"
                    ),
                    .passes(
                        "socket with a limit on its suite",
                        at: "Tests/Fixture Tests/Fixture Tests.swift",
                        "@Suite(.timeLimit(.minutes(1))) struct Echo {\n    @Test func `echoes`() async throws {\n"
                            + "        let listener = try await Socket.TCP.Listener.bind(port: 0)\n    }\n}"
                    ),
                    .breach(
                        "async without a limit",
                        at: "Tests/Fixture Tests/Fixture Tests.swift",
                        "@Test func `writes`() async throws {\n    try await Task { try await database.insert(row) }.value\n}"
                    ),
                    .passes(
                        "async with a limit on its suite",
                        at: "Tests/Fixture Tests/Fixture Tests.swift",
                        "@Suite(.timeLimit(.minutes(1))) struct Store {\n    @Test func `writes`() async throws {\n"
                            + "        try await Task { try await database.insert(row) }.value\n    }\n}"
                    ),
                    .passes(
                        "pure value",
                        at: "Tests/Fixture Tests/Fixture Tests.swift",
                        "@Test func `adds`() {\n    #expect(1 + 1 == 2)\n}"
                    ),
                    .passes(
                        "in a file with one suite named like it",
                        at: "Tests/Fixture Tests/Echo Tests.swift",
                        "@Suite struct `Echo Tests` {\n    @Test func `writes`() async throws {\n"
                            + "        try await Task { try await database.insert(row) }.value\n    }\n}"
                    ),
                    .passes(
                        "outside tests",
                        at: "Sources/Fixture/Fixture.swift",
                        "@Test func `echoes`() async throws {\n    let listener = try await Socket.TCP.Listener.bind(port: 0)\n}"
                    ),
                ]
            )
        }
    }
#endif
