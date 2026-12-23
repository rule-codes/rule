#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `commercial license`: Self {
            .`commercial license`(published: true)
        }

        public static var `commercial license in private repository`: Self {
            .`commercial license`(published: false)
        }

        public static func `commercial license`(published: Bool) -> Self {
            let source = "let package = Package(name: \"Fixture\")"
            let examples: [Example]
            if published {
                examples = [
                    .passes(
                        "present",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                license: .text(agpl),
                                documents: ["README.md", "LICENSE.md", "LICENSE-COMMERCIAL.md"]
                            )
                        ),
                        source
                    ),
                    .breach(
                        "missing",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(license: .text(agpl), documents: ["README.md", "LICENSE.md"])
                        ),
                        source
                    ),
                    .breach(
                        "in a nested folder",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                license: .text(agpl),
                                documents: ["README.md", "LICENSE.md", "Docs/LICENSE-COMMERCIAL.md"]
                            )
                        ),
                        source
                    ),
                    .outside("unread", at: "Package.swift", source),
                    .outside(
                        "nested manifest",
                        at: Lint.Place("Runner/Package.swift", beside: Lint.Place.Surroundings(license: .absent)),
                        "let package = Package(name: \"Runner\")"
                    ),
                ]
            } else {
                examples = [
                    .outside(
                        "private repository",
                        at: Lint.Place("Package.swift", beside: Lint.Place.Surroundings(license: .absent)),
                        source
                    )
                ]
            }
            return Self(
                "commercial license",
                statement: "every package carries the commercial licence beside the AGPL, in `LICENSE-COMMERCIAL.md` at its root; "
                    + "the package has none.",
                reason: "Copy the file from any package of rule-codes.",
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "the documents beside the root manifest of a published package; a private repository, a nested manifest and a "
                        + "package whose licence was not read are passed over",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
