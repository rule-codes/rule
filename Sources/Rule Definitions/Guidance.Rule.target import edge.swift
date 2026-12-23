#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `target import edge`: Self {
            Self(
                "target import edge",
                statement: "a target imports only the modules its declared dependencies give; riding on another target's build is a "
                    + "scheduling race.",
                reason: nil,
                basis: .judgement("TARGET-IMPORT-EDGE"),
                fix: "declare the target or product dependency.",
                applies: .always,
                check: .detector(
                    sees: "the imports of each target's source files beside the dependencies the manifest declares; toolchain modules "
                        + "and names that begin with an underscore are passed over, and so is every import when a dependency's manifest "
                        + "cannot be read",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "an undeclared import",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                files: [
                                    "Sources/Fixture/Fixture.swift": "import Fixture_Core\nimport Fixture_Other",
                                    "Sources/Fixture Core/Core.swift": "import Foundation",
                                ]
                            )
                        ),
                        """
                        import PackageDescription

                        let package = Package(
                            name: "Fixture",
                            targets: [.target(name: "Fixture Core"), .target(name: "Fixture", dependencies: ["Fixture Core"])]
                        )
                        """
                    ),
                    .passes(
                        "a plugin's tool is not a target of its own",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                files: [
                                    "Sources/Fixture Writer/main.swift": "import Fixture_Core",
                                    "Sources/Fixture Core/Core.swift": "import Foundation",
                                ]
                            )
                        ),
                        """
                        import PackageDescription

                        let package = Package(
                            name: "Fixture",
                            targets: [
                                .target(name: "Fixture Core"),
                                .executableTarget(name: "Fixture Writer", dependencies: ["Fixture Core"]),
                                .plugin(name: "Fixture Plugin", capability: .buildTool(), dependencies: [.target(name: "Fixture Writer")]),
                            ]
                        )
                        """
                    ),
                    .passes(
                        "absent materialized sources",
                        at: "/Controls/TargetImportEdge/Package.swift",
                        """
                        import PackageDescription

                        let package = Package(
                            name: "Fixture",
                            targets: [.target(name: "Fixture")]
                        )
                        """
                    ),
                ]
            )
        }
    }
#endif
