#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `package policy revision 1`: Self {
            let manifest = "// swift-tools-version: 6.4\nimport PackageDescription\n"
            let empty = "let package = Package(name: \"Fixture\", targets: [], swiftLanguageModes: [.v6])"
            let old = "// swift-tools-version: 6.3\nimport PackageDescription\n" + empty
            let target = "let package = Package(name: \"Fixture\", targets: [.target(name: \"Fixture\")], swiftLanguageModes: [.v6])"
            let settings: String =
                "    target.swiftSettings = (target.swiftSettings ?? []) + [.strictMemorySafety(), "
                + ".enableUpcomingFeature(\"ExistentialAny\"), .enableUpcomingFeature(\"InternalImportsByDefault\"), "
                + ".enableUpcomingFeature(\"MemberImportVisibility\"), .enableUpcomingFeature(\"NonisolatedNonsendingByDefault\"), "
                + ".enableExperimentalFeature(\"Lifetimes\"), .enableUpcomingFeature(\"InferIsolatedConformances\")]\n}"
            let loop: String =
                manifest + target + "\n"
                + "for target in package.targets where ![.system, .binary, .plugin].contains(target.type) {\n" + settings
            return Self(
                "package policy revision 1",
                statement: "A manifest declares `swift-tools-version: 6.4` and `swiftLanguageModes: [.v6]`, uses minimum `.v27` for each "
                    + "declared Apple platform and gives every ordinary Swift target its settings.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init("tools version", "the manifest must declare `swift-tools-version: 6.4`."),
                    .init("language mode", "the package must declare `swiftLanguageModes: [.v6]`."),
                    .init("platform", "the declared Apple platform `‹platform›` must use minimum `.v27`."),
                    .init("target setting", "every ordinary Swift target must receive `‹setting›`."),
                ],
                applies: .always,
                check: .detector(
                    sees: "the tools version, the language modes, the Apple platforms and the settings of the ordinary targets of each "
                        + "manifest; a file that is no package manifest is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach("tools 63", at: "Package.swift", old),
                    .passes("tools 64", at: "Package.swift", manifest + empty),
                    .breach("no target settings", at: "Package.swift", count: 7, manifest + target),
                    .passes("settings loop without macro exclusion", at: "Package.swift", loop),
                    .outside("nested non-manifest", at: "Tests/Fixtures/plain/Package.swift", "// swift-tools-version: 6.3\n"),
                    .breach("nested manifest", at: "Tests/Package.swift", old),
                    .passes("versioned manifest", at: "Package@swift-6.4.swift", manifest + empty),
                ]
            )
        }
    }
#endif
