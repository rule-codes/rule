#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `path dependency`: Self {
            Self(
                "path dependency",
                statement: "a package dependency is declared by URL, or by path in one of three forms: the nested test manifest "
                    + "`Tests/Package.swift` naming its parent as `.package(path: \"..\")`; a leaf naming its parent as "
                    + "`.package(name: \"<the parent's package name>\", path: \"..\")`; and a film leaf `<parent>-film` naming its "
                    + "sibling app leaf as `.package(name: \"<parent>-app\", path: \"../<parent>-app\")`.",
                reason: "Local checkouts are provided by the workspace, not by the manifest.",
                basis: .judgement("PACKAGE-PATH-DEPENDENCY"),
                fix: nil,
                applies: .manifest,
                check: .detector(
                    sees: "each `.package` with a `path:` in a manifest; the three admitted forms are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "local package",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", "
                            + "dependencies: [.package(path: \"../swift-owner\")])"
                    ),
                    .breach(
                        "named local package",
                        at: "Package@swift-6.4.swift",
                        "let dependency = Package.Dependency.package(name: \"swift-owner\", path: \"../swift-owner\")"
                    ),
                    .passes(
                        "by URL",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", dependencies: ["
                            + ".package(url: \"https://github.com/rule-codes/owner\", branch: \"main\")])"
                    ),
                    .passes(
                        "nested test manifest parent",
                        at: "Tests/Package.swift",
                        "let package = Package(name: \"testing\", "
                            + "dependencies: [.package(path: \"..\")])"
                    ),
                    .breach(
                        "nested test manifest sibling",
                        at: "Tests/Package.swift",
                        "let package = Package(name: \"testing\", "
                            + "dependencies: [.package(path: \"..\"), .package(path: \"../../swift-owner\")])"
                    ),
                    .breach(
                        "named parent without a parent manifest",
                        at: "Package.swift",
                        "let package = Package(name: \"fixture-server\", "
                            + "dependencies: [.package(name: \"fixture\", path: \"..\")])"
                    ),
                    .breach(
                        "film leaf without a parent manifest",
                        at: "fixture-film/Package.swift",
                        "let package = Package(name: \"fixture-film\", "
                            + "dependencies: [.package(name: \"fixture-app\", path: \"../fixture-app\")])"
                    ),
                    .passes(
                        "url",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", dependencies: ["
                            + ".package(url: \"https://github.com/rule-codes/owner\", branch: \"main\")])"
                    ),
                    .passes(
                        "target path",
                        at: "Package.swift",
                        "let target = Target.target(name: \"Fixture\", path: \"Sources/Fixture\")"
                    ),
                    .outside(
                        "outside manifest",
                        at: "Sources/Fixture/Fixture.swift",
                        "let dependency = Package.Dependency.package(path: \"../swift-owner\")"
                    ),
                ]
            )
        }
    }
#endif
