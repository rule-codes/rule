#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing
    import Text

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `unused package dependency Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`unused package dependency Tests` {
        static func findings(_ source: Swift::String) -> [Diagnostic.Record] {
            Lint.Rule.`unused package dependency`.observe(Lint.Source.parsed(from: source, file: "Package.swift"), .warning)
                .findings
        }
    }

    extension `Lint.Rule Tests`.`unused package dependency Tests`.Unit {
        @Test
        func `a declaration with a trait that no target names is flagged at the declaration`() {
            let findings = `Lint.Rule Tests`.`unused package dependency Tests`.findings(
                """
                let package = Package(
                    name: "performer",
                    dependencies: [
                        .package(url: "https://github.com/rule-codes/motion", branch: "main"),
                        .package(url: "https://github.com/rule-codes/geometry.git", branch: "main", traits: ["Affine"]),
                    ],
                    targets: [
                        .target(name: "Performer", dependencies: [.product(name: "Motion", package: "motion")]),
                    ]
                )
                """
            )
            #expect(findings.count == 1)
            #expect(findings.first?.location.line == 5)
            #expect(findings.first?.message.contains("`geometry`") == true)
            #expect(findings.first?.message.contains("toolchain-issues#51") == true)
        }

        @Test
        func `a package named by a by-name dependency, a plugin or its name is used`() {
            let findings = `Lint.Rule Tests`.`unused package dependency Tests`.findings(
                """
                let package = Package(
                    name: "owner",
                    dependencies: [
                        .package(url: "https://github.com/rule-codes/Kernel", branch: "main"),
                        .package(url: "https://github.com/swiftlang/swift-docc-plugin", from: "1.0.0"),
                        .package(name: "Legacy", path: "../legacy-checkout"),
                    ],
                    targets: [
                        .target(
                            name: "Owner",
                            dependencies: [.product(name: "Kernel", package: "kernel"), .product(name: "L", package: "Legacy")],
                            plugins: [.plugin(name: "Docs", package: "swift-docc-plugin")]
                        ),
                    ]
                )
                """
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`unused package dependency Tests`.`Edge Case` {
        @Test
        func `a computed test dependency list does not make the manifest unmeasured`() {
            let observation = Lint.Rule.`unused package dependency`.observe(
                Lint.Source.parsed(
                    from: """
                        let testDependencies: [Target.Dependency] = []
                        let package = Package(
                            name: "owner",
                            targets: [.target(name: "Owner"), .testTarget(name: "Owner Tests", dependencies: testDependencies)]
                        )
                        """,
                    file: "Package.swift"
                ),
                .warning
            )
            #expect(observation.coverage == .measured)
        }
    }
#endif
