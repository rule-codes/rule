#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `state library`: Self {
            Self(
                "state library",
                statement: "Logic lives in rule.codes' `feature`, and no code of a product, root or leaf, names another state library.",
                reason: nil,
                basis: .judgement("L3"),
                fix: nil,
                cases: [
                    .init(
                        "import",
                        "Logic lives in rule.codes' `feature`, and no code of a product, root or leaf, names another state library. "
                            + "Here: `‹module›` is imported. Fix: write the feature with `feature`'s `@Feature`."
                    ),
                    .init(
                        "first Composable Architecture",
                        citing: [],
                        "Logic lives in rule.codes' `feature`: no code uses the first Composable Architecture. Here: ‹detail›. [L3] "
                            + "This rule checks for the first Composable Architecture: `import ComposableArchitecture1`, `@Reducer`, "
                            + "`Reduce`, `@ObservableState`, `ViewStore` in every source file of the app, adapters included (tests are "
                            + "exempt). Logic lives in rule.codes' `feature`. Fix: `@Feature` and `Update` from `feature`."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "in a manifest, the imports of a Composable Architecture module in its targets; in a source, the first "
                        + "Composable Architecture's import, macros and types, passing over tests",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "imported in a root",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Acme Books Feature/Shelf.swift": "import ComposableArchitecture\nimport "
                                    + "Interface_ComposableArchitecture"
                            ])
                        ),
                        count: 2,
                        #"let package = Package(name: "acme-books", targets: [.target(name: "Acme Books Feature")])"#
                    ),
                    .breach(
                        "in an app leaf",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Acme Books Feature/Shelf.swift": "import ComposableArchitecture\nimport Feature"
                            ])
                        ),
                        #"""
                        let package = Package(name: "acme-books-app", dependencies: [.package(name: "acme-books", path: "..")], targets: [
                            .target(name: "Acme Books Feature")
                        ])
                        """#
                    ),
                    .breach(
                        "in a leaf nested in the repository",
                        at: Lint.Place(
                            "acme-books-app/Package.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "acme-books-app/Sources/Acme Books SwiftUI/Shelf.swift": "import ComposableArchitecture"
                            ])
                        ),
                        #"let package = Package(name: "acme-books-app", targets: [.target(name: "Acme Books SwiftUI")])"#
                    ),
                    .passes(
                        "feature imported in a root",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Acme Books Feature/Shelf.swift": "import Feature\nimport Feature_Interface"
                            ])
                        ),
                        #"let package = Package(name: "acme-books", targets: [.target(name: "Acme Books Feature")])"#
                    ),
                    .breach(
                        "the first Composable Architecture",
                        at: "Sources/Acme Books Feature/Sweep.swift",
                        count: 5,
                        """
                        import ComposableArchitecture1
                        @Reducer struct Sweep {
                          @ObservableState struct State {}
                          var body: some Reducer<State, Action> { Reduce { state, action in .none } }
                        }
                        struct Row { let store: ViewStoreOf<Sweep> }
                        """
                    ),
                    .passes(
                        "a feature",
                        at: "Sources/Acme Books Feature/Sweep.swift",
                        """
                        import Feature
                        @Feature struct Sweep {
                          struct State {}
                          var body: some Feature { Update { state, action in } }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
