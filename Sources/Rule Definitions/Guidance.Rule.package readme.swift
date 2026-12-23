#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `package readme`: Self {
            Self(
                "package readme",
                statement: "every package folder holds a `README.md`.",
                reason: nil,
                basis: .judgement("K1"),
                fix: nil,
                applies: .rootManifest,
                check: .detector(
                    sees: "the root and each nested package folder of the repository and the documents in them; a folder under `Tests` "
                        + "is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "missing in the root and a leaf",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["census-server/README.md"],
                                packages: ["census-server", "census-app"]
                            )
                        ),
                        count: 2,
                        "let package = Package(name: \"census\")"
                    ),
                    .passes(
                        "in every package folder",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                documents: ["README.md", "census-server/README.md"],
                                packages: ["census-server", "Tests/Fixtures/Valid"]
                            )
                        ),
                        "let package = Package(name: \"census\")"
                    ),
                    .outside(
                        "a nested manifest",
                        at: "census-server/Package.swift",
                        "let package = Package(name: \"census-server\")"
                    ),
                ]
            )
        }
    }
#endif
