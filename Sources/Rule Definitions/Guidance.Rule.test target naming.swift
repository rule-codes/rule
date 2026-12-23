#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `test target naming`: Self {
            Self(
                "test target naming",
                statement: "a test target tests exactly one target.",
                reason: nil,
                basis: .judgement("PACKAGE-TEST-TARGET-NAMING"),
                fix: nil,
                cases: [
                    .init("suffix", "`‹test›` must be named `<Target> Tests`."),
                    .init("unknown target", "`‹test›` names no target of this package; a test target tests exactly one target."),
                    .init("declared twice", "`‹test›` is declared twice; one test target per target."),
                ],
                applies: .manifest,
                check: .detector(
                    sees: "the literal names of the test targets of a manifest beside those of its other targets; Integration, "
                        + "Conformance and Performance test targets named for a target, or for none, are passed over, as are a "
                        + "target's `Live Tests` and `Journeys`",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "matching",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", targets: ["
                            + ".target(name: \"Fixture Core\"), .testTarget(name: \"Fixture Core Tests\")])"
                    ),
                    .breach(
                        "missing suffix",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", targets: ["
                            + ".target(name: \"Fixture Core\"), .testTarget(name: \"FixtureCoreTests\")])"
                    ),
                    .passes(
                        "cross-target integration",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", targets: ["
                            + ".target(name: \"Fixture Core\"), .testTarget(name: \"Fixture Core Integration Tests\")])"
                    ),
                    .passes(
                        "journeys and live tests",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", targets: ["
                            + ".target(name: \"Fixture\"), .testTarget(name: \"Fixture Journeys\"), .testTarget(name: \"Fixture Live Tests\")])"
                    ),
                    .breach(
                        "journeys of no target",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", targets: ["
                            + ".target(name: \"Fixture Core\"), .testTarget(name: \"Fixture Journeys\")])"
                    ),
                    .breach(
                        "no subject",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", targets: ["
                            + ".target(name: \"Fixture Core\"), .testTarget(name: \"Fixture Tests\")])"
                    ),
                    .outside(
                        "outside manifest",
                        at: "Sources/Fixture/Fixture.swift",
                        "let target = Target.testTarget(name: \"FixtureTests\")"
                    ),
                ]
            )
        }
    }
#endif
