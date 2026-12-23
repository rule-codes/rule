#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `test function naming`: Self {
            Self(
                "test function naming",
                statement: "`@Test` function name is CamelCase (internal uppercase letters).",
                reason: "CamelCase names are the legacy XCTest pattern (`testInitCreatesEmptyBuffer`) and don't read as "
                    + "documentation in test reports. **Acceptable forms**: (a) backticked descriptive multi-word — "
                    + "`\\`construction from UInt\\``, `\\`init creates empty buffer\\`` (preferred when the test scenario "
                    + "has compound subject); (b) backticked single-word — `\\`comparison\\``, `\\`equality\\`` (used when "
                    + "the test subject is itself a single concept AND backticks add documentation framing); (c) plain "
                    + "single-word identifier — `comparison`, `equality` (when backticks add no value because the "
                    + "identifier is already a valid Swift name without whitespace/special-char/keyword conflict). Rule "
                    + "fires ONLY on CamelCase non-backticked names; both backticked forms and plain non-CamelCase "
                    + "identifiers pass.",
                basis: .judgement("SWIFT-TEST-005"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "the name of a `@Test` function that is not in backticks and has a capital after its first letter",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "camel case",
                        at: "Tests/Testing Tests/Value Tests.swift",
                        "@Test func testCreatesValue() {}"
                    ),
                    .passes(
                        "descriptive identifier",
                        at: "Tests/Testing Tests/Value Tests.swift",
                        "@Test func `creates value`() {}"
                    ),
                    .passes(
                        "non-test function",
                        at: "Sources/Testing Support/Value.swift",
                        "func testCreatesValue() {}"
                    ),
                ]
            )
        }
    }
#endif
