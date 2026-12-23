#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `foundation integration leaf target`: Self {
            Self(
                "foundation integration leaf target",
                statement: "a target named `* Foundation Integration` must be a LEAF — declared as a `.library` or `.executable` product "
                    + "of its own, and depended on by no other target.",
                reason: "A name-based exclusion (the Tier 2 SwiftLint carve-out) grants the Foundation-freedom exception on the name "
                    + "alone and cannot see this. Either declare a dedicated `.library` or `.executable` product exposing only this "
                    + "target, or remove it from whichever other target's `dependencies:` still lists it (per "
                    + "swift-structured-queries#2).",
                basis: .judgement(nil),
                fix: nil,
                applies: .manifest,
                check: .detector(
                    sees: "the targets of a manifest whose names end in ` Foundation Integration`, the products that hold them and the "
                        + "targets that depend on them; a test target's dependency is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "missing product",
                        at: "Package.swift",
                        "let package = Package(products: [], targets: ["
                            + ".target(name: \"Example Foundation Integration\")])"
                    ),
                    .passes(
                        "dedicated product",
                        at: "Package.swift",
                        "let package = Package(products: ["
                            + ".library(name: \"Example Foundation Integration\", "
                            + "targets: [\"Example Foundation Integration\"])], targets: ["
                            + ".target(name: \"Example Foundation Integration\")])"
                    ),
                    .passes(
                        "versioned executable product",
                        at: "Package@swift-6.4.swift",
                        "let package = Package(products: ["
                            + ".executable(name: \"Example Foundation Integration\", "
                            + "targets: [\"Example Foundation Integration\"])], targets: ["
                            + ".executableTarget(name: \"Example Foundation Integration\")])"
                    ),
                    .passes(
                        "typed manifest vocabulary",
                        at: "Package.swift",
                        "extension String { static let css: Self = \"CSS\"; "
                            + "static let cssTheming: Self = \"CSS Theming\"; "
                            + "var tests: Self { self + \" Tests\" } }; "
                            + "extension Target.Dependency { static var cssTheming: Self { "
                            + ".target(name: .cssTheming) } }; "
                            + "let package = Package(products: ["
                            + ".library(name: \"CSS Theming Foundation Integration\", "
                            + "targets: [\"CSS Theming Foundation Integration\"])], targets: ["
                            + ".target(name: .cssTheming), "
                            + ".target(name: \"CSS Theming Foundation Integration\", "
                            + "dependencies: [.cssTheming]), "
                            + ".testTarget(name: .css.tests, dependencies: [.cssTheming])])"
                    ),
                    .passes(
                        "tested by its own test target",
                        at: "Package.swift",
                        "let package = Package(products: ["
                            + ".library(name: \"Example Foundation Integration\", "
                            + "targets: [\"Example Foundation Integration\"])], targets: ["
                            + ".target(name: \"Example Foundation Integration\"), "
                            + ".testTarget(name: \"Example Foundation Integration Tests\", "
                            + "dependencies: [\"Example Foundation Integration\"])])"
                    ),
                    .breach(
                        "depended on by a library target",
                        at: "Package.swift",
                        "let package = Package(products: ["
                            + ".library(name: \"Example Foundation Integration\", "
                            + "targets: [\"Example Foundation Integration\"])], targets: ["
                            + ".target(name: \"Example Foundation Integration\"), "
                            + ".target(name: \"Example\", dependencies: [\"Example Foundation Integration\"]), "
                            + ".testTarget(name: \"Example Tests\", dependencies: [\"Example\"])])"
                    ),
                    .breach(
                        "typed name missing product",
                        at: "Package.swift",
                        "extension String { static let integration: Self = "
                            + "\"Example Foundation Integration\" }; "
                            + "let package = Package(products: [], targets: ["
                            + ".target(name: .integration)])"
                    ),
                ]
            )
        }
    }
#endif
