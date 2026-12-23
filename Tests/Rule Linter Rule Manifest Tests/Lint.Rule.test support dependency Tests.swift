#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing
    import Text

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `test support dependency Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`test support dependency Tests` {
        static func findings(_ source: Swift::String) -> [Diagnostic.Record] {
            Lint.Rule.`test support dependency`.observe(Lint.Source.parsed(from: source, file: "Package.swift"), .warning)
                .findings
        }
    }

    extension `Lint.Rule Tests`.`test support dependency Tests`.Unit {
        @Test
        func `a Test Support target taking a library product is flagged at the edge`() {
            let findings = `Lint.Rule Tests`.`test support dependency Tests`.findings(
                """
                let package = Package(
                    name: "swift-owner",
                    targets: [
                        .target(name: "Owner"),
                        .target(
                            name: "Owner Test Support",
                            dependencies: [
                                .target(name: "Owner"),
                                .product(name: "Glob", package: "swift-glob"),
                            ]
                        ),
                    ]
                )
                """
            )
            #expect(findings.count == 1)
            #expect(findings.first?.location.line == 9)
            #expect(findings.first?.message.contains("`Glob` of `swift-glob`, which is not a Test Support product") == true)
        }

        @Test
        func `a library target taking its own Test Support is flagged`() {
            let findings = `Lint.Rule Tests`.`test support dependency Tests`.findings(
                """
                let package = Package(name: "swift-owner", targets: [
                    .target(name: "Owner Test Support"),
                    .target(name: "Owner Glob", dependencies: ["Owner Test Support"]),
                ])
                """
            )
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`Owner Glob` is not a test target and depends on `Owner Test Support`") == true)
        }

        @Test
        func `test targets and Test Support chains are clean`() {
            let findings = `Lint.Rule Tests`.`test support dependency Tests`.findings(
                """
                let package = Package(name: "swift-owner", targets: [
                    .target(name: "Owner"),
                    .target(name: "Owner Test Support", dependencies: [
                        "Owner",
                        .product(name: "Glob Test Support", package: "swift-glob"),
                    ]),
                    .testTarget(name: "Owner Tests", dependencies: [
                        "Owner Test Support",
                        .product(name: "Glob", package: "swift-glob"),
                    ]),
                ])
                """
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`test support dependency Tests`.`Edge Case` {
        @Test
        func `an executable that links Test Support is flagged`() {
            let findings = `Lint.Rule Tests`.`test support dependency Tests`.findings(
                """
                let package = Package(name: "swift-owner", targets: [
                    .executableTarget(name: "owner", dependencies: [
                        .product(name: "Owner Test Support", package: "swift-owner-fixtures"),
                    ]),
                ])
                """
            )
            #expect(findings.count == 1)
        }
    }
#endif
