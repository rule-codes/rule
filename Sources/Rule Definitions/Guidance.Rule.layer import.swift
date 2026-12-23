#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `layer import`: Self {
            Self(
                "layer import",
                statement: "Features, views and adapters work through the product's `@Interface` contracts; the composition (`… "
                    + "App`, `… Server`) plugs the implementations in.",
                reason: nil,
                basis: .judgement("L7"),
                fix: nil,
                cases: [
                    .init(
                        "framework in a presentation",
                        citing: ["L1", "L7"],
                        "`‹module›` is imported by ‹target›. This rule checks a Feature or SwiftUI target's imports for the database "
                            + "(swift-sqlite, GRDB, a `… Store`, `… SQLite`, `… Schema` or `… SQL` target) and Apple framework adapters, and "
                            + "an adapter's for a `… Store` . Features, views and adapters work through the product's `@Interface` "
                            + "contracts; the composition (`… App`, `… Server`) plugs the implementations in. Fix: depend on the contract, "
                            + "and move the code that needs the implementation into its target."
                    ),
                    .init(
                        "target dependency",
                        citing: ["L1", "L7", "V3"],
                        "`‹target›` depends on `‹dependency›`. A Feature works through the core's client contracts, `Words`, `View` "
                            + "and `Dependency`; a view adds only features and views; an adapter or use case never uses a `Store`; a `Store` "
                            + "never uses a feature, view or composition. Fix: depend on the contract, and let the composition (`‹product› "
                            + "App`, `‹product› Server`) plug the implementation in."
                    ),
                    .init(
                        "leaf adapter in a test",
                        "a test target in a product's root depends on no adapter that only a leaf may hold (WebKit, CloudKit, AppKit, "
                            + "UIKit, SwiftUI). `‹target›` depends on `‹dependency›`; test it in the leaf that holds it."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "the imports of a Feature, SwiftUI or adapter target, the target dependencies a manifest declares, "
                        + "and the adapters a root's test targets depend on",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "root test on a swiftui adapter",
                        at: "Package.swift",
                        "let package = Package(name: \"census\", targets: [.target(name: \"Census\"), "
                            + ".testTarget(name: \"Census Tests\", dependencies: [\"Census\", "
                            + ".product(name: \"Feature SwiftUI\", package: \"feature\")])])"
                    ),
                    .passes(
                        "root test on the core",
                        at: "Package.swift",
                        "let package = Package(name: \"census\", targets: [.target(name: \"Census\"), "
                            + ".testTarget(name: \"Census Tests\", dependencies: [\"Census\", "
                            + ".product(name: \"Feature Test Support\", package: \"feature\")])])"
                    ),
                    .passes(
                        "leaf test",
                        at: "census-app/Package.swift",
                        "let package = Package(name: \"census-app\", dependencies: [.package(name: \"census\", "
                            + "path: \"..\")], targets: [.testTarget(name: \"Census SwiftUI Tests\", dependencies: ["
                            + "\"Census SwiftUI\"]), .target(name: \"Census SwiftUI\")])"
                    ),
                    .breach(
                        "the database and an adapter in a Feature target",
                        at: "Sources/Lookout Feature/Settings.swift",
                        count: 5,
                        "import Lookout_SQLite\nimport SQLite\nimport GRDB\nimport Lookout_Schema\nimport Spindles_AppKit"
                    ),
                    .breach(
                        "the database in a SwiftUI target",
                        at: "Sources/Almanac SwiftUI/Inbox.View.swift",
                        "import Almanac_SQL"
                    ),
                    .passes(
                        "interfaces, the bridge and the Composable Architecture in a Feature target",
                        at: "Sources/Lookout Feature/Settings.swift",
                        "import Lookout_Dependency\nimport Interface_ComposableArchitecture\nimport ComposableArchitecture\nimport Spindles"
                    ),
                    .passes(
                        "the database in its composition",
                        at: "Sources/Lookout/Storage.swift",
                        "import Lookout_SQLite\nimport SQLite"
                    ),
                    .breach(
                        "the store in a Feature target",
                        at: "Sources/Acme Books Feature/Desk.swift",
                        "import Acme_Books_Store"
                    ),
                    .breach(
                        "the store in an adapter",
                        at: "Sources/Almanac WebKit/Lector.swift",
                        "import Almanac_Store\nimport WebKit"
                    ),
                    .breach(
                        "a manifest's feature, view and adapter that depend on the store",
                        at: "Package.swift",
                        count: 3,
                        #"""
                        let package = Package(name: "acme.books", targets: [
                            .target(name: "Acme Books Feature", dependencies: [.target(name: "Acme Books"), .target(name: "Acme Books Store")]),
                            .target(name: "Acme Books Mail", dependencies: ["Acme Books Store", "Acme Books"]),
                            .target(name: "Acme Books Store", dependencies: [.target(name: "Acme Books SQL"), .target(name: "Acme Books Feature")]),
                        ])
                        """#
                    ),
                    .passes(
                        "a manifest whose layers hold",
                        at: "Package.swift",
                        #"""
                        let package = Package(name: "acme-books-app", targets: [
                            .target(name: "Acme Books SwiftUI", dependencies: [.product(name: "Acme Books Feature", package: "acme.books")]),
                            .target(name: "Acme Books App", dependencies: [.product(name: "Acme Books Store", package: "acme.books")]),
                        ])
                        """#
                    ),
                ]
            )
        }
    }
#endif
