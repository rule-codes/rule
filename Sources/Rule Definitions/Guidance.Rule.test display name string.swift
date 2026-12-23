#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `test display name string`: Self {
            Self(
                "test display name string",
                statement: "A `@Test` or `@Suite` is named by its declaration, a backticked raw identifier, not by a string display name.",
                reason: "The string duplicates naming into data the compiler cannot check.",
                basis: .judgement("SWIFT-TEST-006"),
                fix: nil,
                cases: [
                    .init(
                        "display name",
                        "`@Test`/`@Suite` carries a string display name whose content could be spelled as a backticked raw identifier. "
                            + "The string duplicates naming into data the compiler cannot check. **Rename required; autofix refused**: "
                            + "changing the declaration token changes identity and requires a reviewed or compiler-aware rename that "
                            + "accounts for references, filters, `#function`, and snapshot keys. The planned result renames the declaration "
                            + "to the backticked descriptive form and drops the string, keeping every trailing trait — `@Test(\"init creates "
                            + "empty buffer\") func x()` becomes `@Test func \\`init creates empty buffer\\`()`; `@Suite(\"Parsing\", "
                            + ".serialized)` becomes `@Suite(.serialized) struct \\`Parsing\\``. **Exempt**: a display string that cannot be "
                            + "a raw identifier — it contains a backtick, a backslash, whitespace other than a plain space, is empty, or is "
                            + "all operator characters."
                    ),
                    .init(
                        "duplicate",
                        "`@Test`/`@Suite` string display name duplicates the declaration's own backticked raw-identifier name. This is "
                            + "a COMPILE ERROR on Swift 6.3/6.4 — the explicit display name repeats the implicit one. **Canonical fix**: "
                            + "delete only the string argument and keep the backticked declaration token, attribute qualification, every "
                            + "trailing trait, and trivia."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "the string display name of a `@Test` or `@Suite`; a string that cannot be a raw identifier is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "descriptive literal",
                        at: "Tests/Testing Tests/Value Tests.swift",
                        "@Test(\"creates value\") func fixture() {}"
                    ),
                    .passes(
                        "declaration name",
                        at: "Tests/Testing Tests/Value Tests.swift",
                        "@Test func `creates value`() {}"
                    ),
                    .passes(
                        "operator boundary",
                        at: "Tests/Testing Tests/Value Tests.swift",
                        "@Test(\"<=>\") func comparison() {}"
                    ),
                ]
            )
        }
    }
#endif
