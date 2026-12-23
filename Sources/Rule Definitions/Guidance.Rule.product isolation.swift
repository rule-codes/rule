#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `product isolation`: Self {
            Self(
                "product isolation",
                statement: "every target of a product is Swift 6 mode with `NonisolatedNonsendingByDefault` and "
                    + "`InferIsolatedConformances`, and `.defaultIsolation(MainActor.self)` sits only on an app leaf's UI "
                    + "targets (`SwiftUI`, `App`, `Intents`) and their tests.",
                reason: nil,
                basis: .judgement("IS1"),
                fix: nil,
                applies: .manifestFile,
                check: .detector(
                    sees: "a manifest's language mode and the features and default isolation of each target; macro, system, "
                        + "binary and plugin targets are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "on a root target",
                        at: "Package.swift",
                        "let package = Package(name: \"census\", targets: [.target(name: \"Census Feature\", "
                            + "swiftSettings: [.defaultIsolation(MainActor.self)])], swiftLanguageModes: [.v6])\n"
                            + "for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {\n"
                            + "    target.swiftSettings = (target.swiftSettings ?? []) + [\n"
                            + "        .enableUpcomingFeature(\"NonisolatedNonsendingByDefault\"),\n"
                            + "        .enableUpcomingFeature(\"InferIsolatedConformances\"),\n    ]\n}\n"
                    ),
                    .breach(
                        "missing features and mode",
                        at: "Package.swift",
                        count: 2,
                        "let package = Package(name: \"census\", targets: [.target(name: \"Census\")])"
                    ),
                    .passes(
                        "on the swiftui target",
                        at: "census-app/Package.swift",
                        "let package = Package(name: \"census-app\", targets: [.target(name: \"Census SwiftUI\", "
                            + "swiftSettings: [.defaultIsolation(MainActor.self)]), .target(name: \"Census App\")], "
                            + "swiftLanguageModes: [.v6])\n"
                            + "for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {\n"
                            + "    target.swiftSettings = (target.swiftSettings ?? []) + [\n"
                            + "        .enableUpcomingFeature(\"NonisolatedNonsendingByDefault\"),\n"
                            + "        .enableUpcomingFeature(\"InferIsolatedConformances\"),\n    ]\n}\n"
                    ),
                    .breach(
                        "on an app-named root target",
                        at: "Package.swift",
                        "let package = Package(name: \"census\", targets: [.target(name: \"Census App\", "
                            + "swiftSettings: [.defaultIsolation(MainActor.self)])], swiftLanguageModes: [.v6])\n"
                            + "for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {\n"
                            + "    target.swiftSettings = (target.swiftSettings ?? []) + [\n"
                            + "        .enableUpcomingFeature(\"NonisolatedNonsendingByDefault\"),\n"
                            + "        .enableUpcomingFeature(\"InferIsolatedConformances\"),\n    ]\n}\n"
                    ),
                    .outside(
                        "outside manifest",
                        at: "Sources/Fixture/Fixture.swift",
                        "let setting = SwiftSetting.defaultIsolation(MainActor.self)"
                    ),
                ]
            )
        }
    }
#endif
