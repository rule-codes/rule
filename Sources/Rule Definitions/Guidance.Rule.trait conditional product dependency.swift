#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `trait conditional product dependency`: Self {
            Self(
                "trait conditional product dependency",
                statement: "a product dependency that only one trait's code uses carries that trait as its condition.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "implied trait",
                        "while rule-codes/toolchain-issues#49 is open, no product dependency carries a condition on a trait that "
                            + "another trait implies. `‹target›` takes it under ‹traits›, which another trait of this package switches on; "
                            + "drop the condition and gate the target's source with `#if` that trait instead. SwiftPM fails to resolve a "
                            + "graph where only an implied trait switches on a trait condition."
                    ),
                    .init(
                        "missing condition",
                        "a product dependency that only one trait's code uses carries that trait as its condition. The source of "
                            + "`‹target›` is wholly behind ‹traits›, yet it takes this product without a condition; add `condition: "
                            + ".when(traits: [‹list›])`. Without it, every consumer resolves and loads the dependency, also with the trait "
                            + "switched off."
                    ),
                ],
                applies: .manifest,
                check: .detector(
                    sees: "the product dependencies of the regular and macro targets of a manifest, their trait conditions and the "
                        + "traits that the target's source is wholly behind",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "conditioned",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", traits: [.trait(name: \"Glob\")], targets: ["
                            + ".target(name: \"Owner Glob\", dependencies: [.product(name: \"Glob\", package: \"swift-glob\", "
                            + "condition: .when(traits: [\"Glob\"]))])])"
                    ),
                    .passes(
                        "unconditional and platform conditions",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", traits: [.trait(name: \"Glob\")], targets: ["
                            + ".target(name: \"Owner Glob\", dependencies: [.product(name: \"Glob\", package: \"swift-glob\"), "
                            + ".product(name: \"Darwin\", package: \"swift-darwin\", condition: .when(platforms: [.macOS]))])])"
                    ),
                    .breach(
                        "implied trait conditioned",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", traits: [.trait(name: \"Full\", "
                            + "enabledTraits: [\"Glob\"]), .trait(name: \"Glob\")], targets: [.target(name: \"Owner Glob\", "
                            + "dependencies: [.product(name: \"Glob\", package: \"swift-glob\", condition: .when(traits: [\"Glob\"]))])])"
                    ),
                    .outside(
                        "outside manifest",
                        at: "Sources/Fixture/Fixture.swift",
                        "let dependency = Target.Dependency.product(name: \"Glob\", package: \"swift-glob\", "
                            + "condition: .when(traits: [\"Glob\"]))"
                    ),
                ]
            )
        }
    }
#endif
