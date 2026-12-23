#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unused package dependency`: Self {
            let statement = "a package dependency that no target uses is removed."
            return Self(
                "unused package dependency",
                statement: statement,
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "unused",
                        "\(statement) No target or plugin of this package names `‹dependency›`, yet SwiftPM reads it in every "
                            + "consumer's graph. Remove the declaration."
                    ),
                    .init(
                        "unused with traits",
                        "\(statement) No target or plugin of this package names `‹dependency›`, yet SwiftPM reads it in every "
                            + "consumer's graph, and the traits it asks for can stop a consumer from resolving "
                            + "(rule-codes/toolchain-issues#51). Remove the declaration."
                    ),
                ],
                applies: .manifest,
                check: .detector(
                    sees: "the package dependencies of a root manifest beside the packages its targets and plugins name; a nested "
                        + "manifest is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "asking for a trait",
                        at: "Package.swift",
                        "let package = Package(name: \"performer\", dependencies: ["
                            + ".package(url: \"https://github.com/rule-codes/geometry\", branch: \"main\", traits: [\"Affine\"]), "
                            + ".package(url: \"https://github.com/rule-codes/motion\", branch: \"main\")], targets: ["
                            + ".target(name: \"Performer\", dependencies: [.product(name: \"Motion\", package: \"motion\")])])"
                    ),
                    .passes(
                        "used by a test target",
                        at: "Package.swift",
                        "let package = Package(name: \"performer\", dependencies: ["
                            + ".package(url: \"https://github.com/rule-codes/sqlite.git\", branch: \"main\")], targets: ["
                            + ".target(name: \"Performer\"), .testTarget(name: \"Performer Tests\", dependencies: ["
                            + "\"Performer\", .product(name: \"SQLite\", package: \"sqlite\")])])"
                    ),
                    .outside(
                        "in a nested package",
                        at: "owner-app/Package.swift",
                        "let package = Package(name: \"owner-app\", dependencies: ["
                            + ".package(name: \"owner\", path: \"..\"), "
                            + ".package(url: \"https://github.com/rule-codes/geometry\", branch: \"main\", traits: [\"Affine\"])], "
                            + "targets: [.target(name: \"Owner App\", dependencies: [.product(name: \"Owner\", package: \"owner\")])])"
                    ),
                    .outside(
                        "outside manifest",
                        at: "Sources/Fixture/Fixture.swift",
                        "let dependency = Package.Dependency.package(url: \"https://github.com/rule-codes/geometry\", branch: \"main\")"
                    ),
                ]
            )
        }
    }
#endif
