#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `product isolation Tests` {
            @Test
            func `default MainActor isolation for every target flags each target that is not a UI target`() {
                let findings = Lint.Rule.`product isolation`.findings(
                    """
                    let package = Package(
                        name: "census-app",
                        targets: [
                            .target(name: "Census SwiftUI"),
                            .target(name: "Census Mail"),
                            .testTarget(name: "Census SwiftUI Tests"),
                        ],
                        swiftLanguageModes: [.v6]
                    )
                    for target in package.targets {
                        target.swiftSettings = (target.swiftSettings ?? []) + [
                            .defaultIsolation(MainActor.self),
                            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
                            .enableUpcomingFeature("InferIsolatedConformances"),
                        ]
                    }
                    """,
                    at: "census-app/Package.swift"
                )
                #expect(findings.count == 1)
                #expect(findings.first?.message.contains("`Census Mail` is not an app leaf's UI target") == true)
            }

            @Test
            func `a feature set on one target only leaves the others missing it`() {
                let findings = Lint.Rule.`product isolation`.findings(
                    """
                    let package = Package(
                        name: "census",
                        targets: [
                            .target(name: "Census", swiftSettings: [
                                .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
                                .enableUpcomingFeature("InferIsolatedConformances"),
                            ]),
                            .target(name: "Census Words"),
                        ],
                        swiftLanguageModes: [.v6]
                    )
                    """,
                    at: "Package.swift"
                )
                #expect(findings.count == 1)
                #expect(findings.first?.message.contains("`Census Words` does not enable") == true)
            }
        }
    }
#endif
