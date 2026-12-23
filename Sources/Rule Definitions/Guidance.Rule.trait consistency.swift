#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `trait consistency`: Self {
            let fixture = { (condition: Swift::String) -> Swift::String in
                "let package = Package(name: \"swift-owner\", traits: [.trait(name: \"Parser\")], "
                    + "dependencies: [.package(url: \"https://github.com/rule-codes/parser\", branch: \"main\")], "
                    + "targets: [.target(name: \"Owner\", dependencies: ["
                    + ".product(name: \"Parser\", package: \"swift-parser\"\(condition))])])"
            }
            let beside = Lint.Place.Surroundings(
                files: ["Sources/Owner/exports.swift": "#if Parser\n@_exported public import Parser\n#endif"]
            )
            return Self(
                "trait consistency",
                statement: "a dependency that is conditioned on traits is imported only inside a guard that implies one of them.",
                reason: nil,
                basis: .judgement("PACKAGE-TRAIT-GATED-IMPORT"),
                fix: nil,
                cases: [
                    .init(
                        "unguarded import",
                        "`‹dependency›` is conditioned on traits ‹traits› in target `‹target›`, but `‹path›:‹line›` imports `‹module›` "
                            + "outside a guard that implies one of them; with those traits off the import has no module to find."
                    )
                ],
                applies: .manifest,
                check: .detector(
                    sees: "the imports in each target's sources of a dependency the manifest conditions on traits, and the `#if` guards "
                        + "around them",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "every import guarded, dependency unconditional",
                        at: Lint.Place("Package.swift", beside: beside),
                        fixture("")
                    ),
                    .passes(
                        "every import guarded and conditioned",
                        at: Lint.Place("Package.swift", beside: beside),
                        fixture(", condition: .when(traits: [\"Parser\"])")
                    ),
                    .passes(
                        "one import unguarded",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                files: [
                                    "Sources/Owner/exports.swift": "#if Parser\n@_exported public import Parser\n#endif",
                                    "Sources/Owner/Owner.swift": "import Parser",
                                ]
                            )
                        ),
                        fixture("")
                    ),
                    .passes(
                        "conditioned import under a trait-defined condition",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                files: ["Sources/Owner/Owner.swift": "#if OWNER_PARSER\nimport Parser\n#endif"]
                            )
                        ),
                        "let package = Package(name: \"swift-owner\", traits: [.trait(name: \"Parser\")], "
                            + "dependencies: [.package(url: \"https://github.com/rule-codes/parser\", branch: \"main\")], "
                            + "targets: [.target(name: \"Owner\", dependencies: ["
                            + ".product(name: \"Parser\", package: \"swift-parser\", condition: .when(traits: [\"Parser\"]))], "
                            + "swiftSettings: [.define(\"OWNER_PARSER\", .when(traits: [\"Parser\"]))])])"
                    ),
                    .breach(
                        "conditioned import outside its guard",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                files: ["Sources/Owner/Owner.swift": "import Parser"]
                            )
                        ),
                        fixture(", condition: .when(traits: [\"Parser\"])")
                    ),
                    .passes(
                        "guard of an undeclared identifier",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                files: ["Sources/Owner/exports.swift": "#if DEBUG\nimport Parser\n#endif"]
                            )
                        ),
                        fixture("")
                    ),
                    .outside(
                        "outside manifest",
                        at: "Sources/Owner/exports.swift",
                        "#if Parser\nimport Parser\n#endif"
                    ),
                ]
            )
        }
    }
#endif
