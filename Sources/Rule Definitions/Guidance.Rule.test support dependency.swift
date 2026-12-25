#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `test support dependency`: Self {
            Self(
                "test support dependency",
                statement: "`<Thing> Test Support` depends on its own package's targets and on other packages' Test Support "
                    + "products, taking another product only where no Test Support product of that package gives its module, and "
                    + "only test targets and the package's Embedded test program (an executable target whose name ends in "
                    + "`Embedded Tests`) depend on it.",
                reason: nil,
                basis: .judgement("I5"),
                fix: nil,
                applies: .manifest,
                check: .detector(
                    sees: "the dependencies of each target of a manifest, and in a dependency's checkout its Test Support products "
                        + "and what they re-export; test targets, the Embedded test program and a dependency that is not checked "
                        + "out are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "on a library product that Test Support gives",
                        at: Lint.Place(
                            "Package.swift",
                            beside: .init(
                                files: [
                                    ".build/checkouts/glob/Package.swift": """
                                    let package = Package(
                                        name: "glob",
                                        products: [.library(name: "Glob", targets: ["Glob"]), .library(name: "Glob Test Support", targets: ["Glob Test Support"])],
                                        targets: [.target(name: "Glob"), .target(name: "Glob Test Support", dependencies: ["Glob"])]
                                    )
                                    """,
                                    ".build/checkouts/glob/Sources/Glob Test Support/exports.swift": "@_exported public import Glob",
                                ],
                                onDisk: true
                            )
                        ),
                        """
                        let package = Package(
                            name: "owner",
                            dependencies: [.package(url: "https://github.com/rule-codes/glob", branch: "main")],
                            targets: [.target(name: "Owner Test Support", dependencies: [.product(name: "Glob", package: "glob")])]
                        )
                        """
                    ),
                    .passes(
                        "on a library product of a package without Test Support",
                        at: Lint.Place(
                            "Package.swift",
                            beside: .init(
                                files: [
                                    ".build/checkouts/glob/Package.swift": """
                                    let package = Package(
                                        name: "glob",
                                        products: [.library(name: "Glob", targets: ["Glob"])],
                                        targets: [.target(name: "Glob")]
                                    )
                                    """
                                ],
                                onDisk: true
                            )
                        ),
                        """
                        let package = Package(
                            name: "owner",
                            dependencies: [.package(url: "https://github.com/rule-codes/glob", branch: "main")],
                            targets: [.target(name: "Owner Test Support", dependencies: [.product(name: "Glob", package: "glob")])]
                        )
                        """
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
