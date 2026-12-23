#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unnamed product trait`: Self {
            Self(
                "unnamed product trait",
                statement: "each consumer names the traits it uses: a manifest that takes a product whose target's source is wholly "
                    + "behind a trait names that trait where it declares the package.",
                reason: nil,
                basis: .judgement("I7"),
                fix: nil,
                applies: .manifest,
                check: .detector(
                    sees: "the products each target takes from a dependency and the trait gate of their sources; a dependency that is "
                        + "not checked out is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "a product behind a trait",
                        at: Lint.Place(
                            "Package.swift",
                            beside: .init(
                                files: [
                                    ".build/checkouts/router/Package.swift": """
                                    let package = Package(
                                        name: "router",
                                        products: [.library(name: "Router Reply", targets: ["Router Reply"])],
                                        traits: [.trait(name: "Either")],
                                        targets: [.target(name: "Router Reply")]
                                    )
                                    """,
                                    ".build/checkouts/router/Sources/Router Reply/Reply.swift": "#if Either\npublic enum Reply {}\n#endif",
                                ],
                                onDisk: true
                            )
                        ),
                        """
                        let package = Package(
                            name: "owner",
                            dependencies: [.package(url: "https://github.com/rule-codes/router", branch: "main")],
                            targets: [.target(name: "Owner", dependencies: [.product(name: "Router Reply", package: "router")])]
                        )
                        """
                    ),
                    .passes(
                        "without dependency checkouts",
                        at: "Package.swift",
                        "let package = Package(name: \"owner\", dependencies: ["
                            + ".package(url: \"https://github.com/rule-codes/http-router\", branch: \"main\")], targets: ["
                            + ".target(name: \"Owner\", dependencies: ["
                            + ".product(name: \"HTTP Router Reply\", package: \"http-router\")])])"
                    ),
                ]
            )
        }
    }
#endif
