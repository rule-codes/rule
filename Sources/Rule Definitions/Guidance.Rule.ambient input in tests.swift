#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `ambient input in tests`: Self {
            let session: Path::Path = "Tests/Census Tests/Session Tests.swift"
            return Self(
                "ambient input",
                statement: "a test with its own time, chance or environment is a different test on each run.",
                reason: nil,
                basis: .judgement("E1"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a date, UUID, clock, random draw or read of the environment that a test makes for itself; a known value, a "
                        + "live test target and a source file are passed over",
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
                        "@Test func `connects`() { #expect(ProcessInfo.processInfo.environment[\"HOST\"] == nil) }"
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
