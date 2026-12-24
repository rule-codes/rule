#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unimported product`: Self {
            let beside = Lint.Place.Surroundings(
                files: ["Sources/Fixture/Fixture.swift": "import Foundation"]
            )
            return Self(
                "unimported product",
                statement: "a target lists only the products whose modules it imports, whose macros it expands, "
                    + "or whose code is found at run time by name.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "unimported",
                        "target `‹target›` lists the product `‹product›`, and no source file of the target imports a module of it. "
                            + "Remove the entry; a product that only a macro expansion needs, "
                            + "or that code finds at run time by name, is not a finding."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "the products each target of a manifest lists beside the imports of the target's source files; a product with "
                        + "a macro, a module that gives a function a fixed symbol name or whose package looks up a symbol "
                        + "of it, a product whose library file a source names, and a target with no Swift source are "
                        + "passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "no source imports it",
                        at: Lint.Place("Package.swift", beside: beside),
                        """
                        import PackageDescription

                        let package = Package(
                            name: "Fixture",
                            dependencies: [.package(url: "https://github.com/rule-codes/time", branch: "main")],
                            targets: [.target(name: "Fixture", dependencies: [.product(name: "Time", package: "time")])]
                        )
                        """
                    ),
                    .passes(
                        "a source imports it",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(
                                files: ["Sources/Fixture/Fixture.swift": "public import Time"]
                            )
                        ),
                        """
                        import PackageDescription

                        let package = Package(
                            name: "Fixture",
                            dependencies: [.package(url: "https://github.com/rule-codes/time", branch: "main")],
                            targets: [.target(name: "Fixture", dependencies: [.product(name: "Time", package: "time")])]
                        )
                        """
                    ),
                    .passes(
                        "a macro product is not imported",
                        at: Lint.Place("Package.swift", beside: beside),
                        """
                        import PackageDescription

                        let package = Package(
                            name: "Fixture",
                            dependencies: [.package(url: "https://github.com/rule-codes/coder", branch: "main")],
                            targets: [.target(name: "Fixture", dependencies: [.product(name: "Coder Macros", package: "coder")])]
                        )
                        """
                    ),
                    .passes(
                        "a macro product in the singular is not imported",
                        at: Lint.Place("Package.swift", beside: beside),
                        """
                        import PackageDescription

                        let package = Package(
                            name: "Fixture",
                            dependencies: [.package(url: "https://github.com/rule-codes/functor", branch: "main")],
                            targets: [
                                .target(
                                    name: "Fixture",
                                    dependencies: [.product(name: "Functor Traversable Macro", package: "functor")]
                                )
                            ]
                        )
                        """
                    ),
                    .passes(
                        "absent materialized sources",
                        at: "/Controls/UnimportedProduct/Package.swift",
                        """
                        import PackageDescription

                        let package = Package(
                            name: "Fixture",
                            targets: [.target(name: "Fixture", dependencies: [.product(name: "Time", package: "time")])]
                        )
                        """
                    ),
                ]
            )
        }
    }
#endif
