#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `ambient input in tests`: Self {
            let session: Path::Path = "Tests/Census Tests/Session Tests.swift"
            return Self(
                "ambient input",
                statement: "a test gives the same result on every run, so time, chance or environment that can change what it concludes is "
                    + "written down or handed in.",
                reason: "Write a known date, a seeded generator or a known value. No breach: a unique name for a scratch file, a test "
                    + "that measures time or guards against a hang, a condition that says whether a test runs, and a test whose subject is "
                    + "the environment or the clock.",
                basis: .judgement("E1"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a date, a random draw without a generator, and a read of the environment that a test makes for itself; a UUID or "
                        + "draw written into a text, such as a file name, a clock, a condition on a test, a read of the environment that "
                        + "the test itself checks, a known value, a live test target and a source file are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "date and draw in a test",
                        at: Lint.Place(session),
                        count: 2,
                        "@Test func `opens`() { let now = Date(); #expect(Session(at: now, id: .random(in: 0...9)).isOpen) }"
                    ),
                    .breach(
                        "environment in a test",
                        at: Lint.Place(session),
                        "@Test func `connects`() { let host = getenv(\"HOST\"); #expect(Session(host).isOpen) }"
                    ),
                    .passes(
                        "environment that the test checks",
                        at: Lint.Place(session),
                        "@Test func `reads`() { #expect(ProcessInfo.processInfo.environment[\"HOST\"] == nil) }"
                    ),
                    .passes(
                        "condition on a test",
                        at: Lint.Place(session),
                        "@Test(.enabled(if: getenv(\"HOST\") != nil)) func `connects`() { #expect(Session().isOpen) }"
                    ),
                    .passes(
                        "unique name of a scratch file",
                        at: Lint.Place(session),
                        "@Test func `saves`() { let name = \"session-\\(UUID().uuidString)-\\(Int.random(in: 0...9))\"; #expect(Session(name).isOpen) }"
                    ),
                    .passes(
                        "clock that measures time",
                        at: Lint.Place(session),
                        "@Test func `answers`() { let start = ContinuousClock.now; #expect(ContinuousClock.now - start < .seconds(3)) }"
                    ),
                    .passes(
                        "known values in a test",
                        at: Lint.Place(session),
                        "@Test func `opens`() { #expect(Session(at: Date(timeIntervalSince1970: 0)).isOpen) }"
                    ),
                    .passes(
                        "in an owner's live tests",
                        at: "Tests/Census Live Tests/Session Tests.swift",
                        "@Test func `connects`() { #expect(getenv(\"HOST\") != nil) }"
                    ),
                    .outside("in a source file", at: "Sources/Census/Session.swift", "let now = Date()"),
                ]
            )
        }
    }
#endif
