#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `test support dependency`: Self {
            Self(
                "test support dependency",
                statement: "`<Thing> Test Support` depends on its own package's targets and on other packages' Test Support products "
                    + "only, and only test targets and the package's Embedded test program (an executable target whose name ends in "
                    + "`Embedded Tests`) depend on it.",
                reason: nil,
                basis: .judgement("I5"),
                fix: nil,
                applies: .manifest,
                check: .detector(
                    sees: "the dependencies of each target of a manifest; test targets and the Embedded test program are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "on a library product",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", targets: ["
                            + ".target(name: \"Owner\"), "
                            + ".target(name: \"Owner Test Support\", dependencies: [.target(name: \"Owner\"), "
                            + ".product(name: \"Glob\", package: \"swift-glob\")])])"
                    ),
                    .passes(
                        "on own targets and other test support",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", targets: ["
                            + ".target(name: \"Owner\"), "
                            + ".target(name: \"Owner Test Support\", dependencies: [\"Owner\", "
                            + ".product(name: \"Glob Test Support\", package: \"swift-glob\")]), "
                            + ".testTarget(name: \"Owner Tests\", dependencies: [\"Owner\", \"Owner Test Support\"])])"
                    ),
                    .passes(
                        "of an embedded test program",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", targets: ["
                            + ".target(name: \"Owner\"), "
                            + ".target(name: \"Owner Test Support\", dependencies: [.target(name: \"Owner\")]), "
                            + ".executableTarget(name: \"Owner Embedded Tests\", dependencies: [.target(name: \"Owner\"), "
                            + ".target(name: \"Owner Test Support\")])])"
                    ),
                    .breach(
                        "of a library target",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", targets: ["
                            + ".target(name: \"Owner\", dependencies: [.product(name: \"Glob Test Support\", "
                            + "package: \"swift-glob\")])])"
                    ),
                    .outside(
                        "outside manifest",
                        at: "Sources/Fixture/Fixture.swift",
                        "let dependency = Target.Dependency.product(name: \"Glob Test Support\", package: \"swift-glob\")"
                    ),
                ]
            )
        }
    }
#endif
