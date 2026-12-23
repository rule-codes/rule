public import Lint_Place

extension Guidance.Rule<Lint.Place> {
    public static var `dependencies import`: Self {
        Self(
            "dependencies import",
            statement: "a library declares a dependency in a `Dependency` target, reads it in a `Feature` target and sets it in a "
                + "composition (`App`, `Server`, an executable); no other target of a library imports the dependencies library.",
            reason: nil,
            basis: .judgement("L6"),
            fix: nil,
            applies: .packageFile,
            check: .detector(
                sees: "the imports of the dependencies library in the files of each target of a manifest; `Dependency`, `Feature`, "
                    + "`App` and `Server` targets, executables and the library's own package are passed over",
                repair: .cheap
            ),
            examples: [
                .breach(
                    "in a store and a core",
                    at: Lint.Place(
                        "Package.swift",
                        beside: Lint.Place.Surroundings(files: [
                            "Sources/Acme Books/Shelf.swift": "import Dependency",
                            "Sources/Acme Books Store/Store.swift": "import Dependencies",
                        ])
                    ),
                    count: 2,
                    #"let package = Package(name: "acme-books", targets: [.target(name: "Acme Books"), .target(name: "Acme Books Store")])"#
                ),
                .passes(
                    "in its targets",
                    at: Lint.Place(
                        "Package.swift",
                        beside: Lint.Place.Surroundings(files: [
                            "Sources/Acme Books Dependency/Keys.swift": "import Dependency",
                            "Sources/Acme Books Feature/Shelf.swift": "import Dependency",
                            "Sources/Acme Books App/App.swift": "import Dependency",
                            "Sources/acme-books/main.swift": "import Dependency",
                        ])
                    ),
                    #"""
                    let package = Package(name: "acme-books", targets: [
                        .target(name: "Acme Books Dependency"), .target(name: "Acme Books Feature"),
                        .target(name: "Acme Books App"), .executableTarget(name: "acme-books"),
                    ])
                    """#
                ),
                .passes(
                    "in the package of the library",
                    at: Lint.Place(
                        "Package.swift",
                        beside: Lint.Place.Surroundings(files: ["Tests/Support/Trait.swift": "public import Dependency"])
                    ),
                    #"""
                    let package = Package(name: "dependency", targets: [
                        .target(name: "Dependency"), .target(name: "Dependency Test Support", path: "Tests/Support"),
                    ])
                    """#
                ),
            ]
        )
    }
}
