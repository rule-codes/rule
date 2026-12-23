#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `ui test target`: Self {
            Self(
                "ui test target",
                statement: "a product has no `… UI Tests` target; what a person does on screen is tested on the feature the screen sends "
                    + "to.",
                reason: nil,
                basis: .judgement("X1"),
                fix: nil,
                applies: .manifest,
                check: .detector(
                    sees: "the names of the test targets of a manifest",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "declared",
                        at: "census-app/Package.swift",
                        "let package = Package(name: \"census-app\", targets: [.testTarget(name: \"Census UI Tests\")])"
                    ),
                    .passes(
                        "feature tests",
                        at: "Package.swift",
                        "let package = Package(name: \"census\", targets: [.testTarget(name: \"Census Feature Tests\")])"
                    ),
                ]
            )
        }
    }
#endif
