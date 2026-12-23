#if Command
    package let canonicalSettingsTailText: Swift::String = """
        for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
            target.swiftSettings = (target.swiftSettings ?? []) + [
                .strictMemorySafety(),
                .enableUpcomingFeature("ExistentialAny"),
                .enableUpcomingFeature("InternalImportsByDefault"),
                .enableUpcomingFeature("MemberImportVisibility"),
                .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
                .enableUpcomingFeature("InferIsolatedConformances"),
                .enableExperimentalFeature("Lifetimes"),
                .treatAllWarnings(as: .error),
            ]
        }

        """

    package let canonicalSettingsTailInFork: Swift::String = canonicalSettingsTailText.replacing(
        "[.system, .binary, .plugin, .macro]",
        with: "[.system, .binary, .plugin, .macro, .test]"
    )
#endif
