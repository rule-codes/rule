#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `xctest case`: Self {
            Self(
                "xctest case",
                statement: "tests use Swift Testing `@Suite` and `@Test`, not `XCTestCase` subclasses.",
                reason: nil,
                basis: .judgement("TEST-001"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "every class that inherits `XCTestCase`, by that name or as `XCTest.XCTestCase`; text in a string is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach("subclass", at: "Sources/Framework Core/XCTestSubclass.swift", "final class Fixture: XCTestCase {}"),
                    .passes("Testing suite", at: "Sources/Framework Core/TestingSuite.swift", "@Suite struct Fixture {}"),
                    .passes("text", at: "Sources/Framework Core/XCTestText.swift", "let text = \"class Fixture: XCTestCase {}\""),
                ]
            )
        }
    }
#endif
