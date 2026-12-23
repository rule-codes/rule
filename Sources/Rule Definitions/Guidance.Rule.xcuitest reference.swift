#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `xcuitest reference`: Self {
            Self(
                "xcuitest reference",
                statement: "in a test target whose directory name ends in ` UI Tests`, do not import `XCTest` or use an "
                    + "identifier exactly equal to `XCUIApplication`, `XCUIElement`, or `XCUIElementQuery`; UI tests use "
                    + "only Swift Testing's `@Test` and `@Suite`.",
                reason: nil,
                basis: .judgement("TEST-XCUITEST"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "in a test target whose directory ends in ` UI Tests`, each import of `XCTest` and each use of the "
                        + "three XCUI identifiers; other targets are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "application",
                        at: "Tests/Example UI Tests/Launch Tests.swift",
                        "let application = XCUIApplication()"
                    ),
                    .passes(
                        "lawful Swift Testing suite",
                        at: "Tests/Example UI Tests/Launch Tests.swift",
                        "import Testing\n@Suite struct Launch { @Test func starts() {} }"
                    ),
                    .breach(
                        "inside Swift Testing near miss",
                        at: "Tests/Example UI Tests/Launch Tests.swift",
                        "import Testing\n@Test func starts() { _ = XCUIElement.self }"
                    ),
                    .breach(
                        "element query",
                        at: "Tests/Example UI Tests/Query Tests.swift",
                        "let query: XCUIElementQuery"
                    ),
                    .breach(
                        "XCTest import",
                        at: "Tests/Example UI Tests/Launch Tests.swift",
                        "import XCTest"
                    ),
                    .passes(
                        "outside UI test target",
                        at: "Tests/Example Tests/Launch Tests.swift",
                        "let application = XCUIApplication()"
                    ),
                ]
            )
        }
    }
#endif
