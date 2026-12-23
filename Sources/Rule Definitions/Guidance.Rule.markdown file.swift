#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `markdown file`: Self {
            Self(
                "markdown file",
                statement: "A repository's prose is one README.md per package, the root's and each nested package's; besides it only "
                    + "LICENSE.md, LICENSE-COMMERCIAL.md and NOTICE.md beside each README.md, DocC catalogs and test fixtures.",
                reason: "Fold what is still true into a README.md, a type, a test or an issue, and delete the file.",
                basis: .judgement(nil),
                fix: nil,
                applies: .rootManifest,
                check: .detector(
                    sees: "the Markdown documents of the repository; the admitted names in each package, DocC catalogs and test fixtures "
                        + "are passed over",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "readme only",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["README.md"]
                            )
                        ),
                        "let package = Package(name: \"Fixture\")"
                    ),
                    .breach(
                        "others",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["README.md", "Docs/Diagnostics.md", "CLAUDE.md", "CHANGELOG.md", "Sources/Core/README.md"]
                            )
                        ),
                        count: 4,
                        "let package = Package(name: \"Fixture\")"
                    ),
                    .passes(
                        "admitted",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: [
                                    "README.md", "LICENSE.md", "LICENSE-COMMERCIAL.md", "NOTICE.md", "Sources/Core/Core.docc/Core.md",
                                    "Tests/Core Tests/Fixtures/valid/MANIFEST.md", "example-app/README.md",
                                    "example-app/Tests/App Tests/Fixtures/page.md",
                                ],
                                packages: ["example-app"]
                            )
                        ),
                        "let package = Package(name: \"Fixture\")"
                    ),
                    .breach(
                        "nested package licences",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: [
                                    "README.md", "LICENSE.md", "example-server/README.md", "example-server/LICENSE.md",
                                    "example-server/LICENSE-COMMERCIAL.md", "example-server/NOTICE.md", "Docs/LICENSE.md",
                                ],
                                packages: ["example-server"]
                            )
                        ),
                        "let package = Package(name: \"Fixture\")"
                    ),
                    .breach(
                        "nested package",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["README.md", "example-app/README.md", "example-app/Notes.md", "example-film/README.md"],
                                packages: ["example-app"]
                            )
                        ),
                        count: 2,
                        "let package = Package(name: \"Fixture\")"
                    ),
                    .outside(
                        "source",
                        at: Lint.Place(
                            "Sources/Core/Value.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["Docs/Diagnostics.md"]
                            )
                        ),
                        "struct Value {}"
                    ),
                    .outside(
                        "nested manifest",
                        at: Lint.Place(
                            "Runner/Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["Runner/Notes.md"]
                            )
                        ),
                        "let package = Package(name: \"Runner\")"
                    ),
                ]
            )
        }
    }
#endif
