#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import Testing
    import Text

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `trait conditional product dependency Tests` {
            @Suite struct Unit {}
        }
    }

    extension `Lint.Rule Tests`.`trait conditional product dependency Tests` {
        static func findings(
            _ manifest: Swift::String,
            gates: [Swift::String: Swift::Set<Swift::String>] = [:]
        ) -> [Swift::String] {
            manifestTraitConditionalProductDependencyFindings(Manifest.Graph(tree: Parser.parse(source: manifest))) {
                gates[$0] ?? []
            }.map(\.message)
        }

        static func fixed(
            _ manifest: Swift::String,
            gates: [Swift::String: Swift::Set<Swift::String>] = [:]
        ) -> Swift::String? {
            let tree = Parser.parse(source: manifest)
            let repairs = manifestTraitConditionalProductDependencyRepairs(Manifest.Graph(tree: tree)) { gates[$0] ?? [] }
            return manifestTraitConditionalProductDependencyFixed(tree, repairs: repairs)
        }
    }

    extension `Lint.Rule Tests`.`trait conditional product dependency Tests`.Unit {
        @Test
        func `a trait conditioned product dependency is clean`() {
            let findings = Lint.Rule.`trait conditional product dependency`.observe(
                Lint.Source.parsed(
                    from: """
                        let package = Package(
                            name: "ietf-rfc-791",
                            traits: [.trait(name: "Binary"), .trait(name: "Text")],
                            targets: [
                                .target(
                                    name: "RFC 791",
                                    dependencies: [
                                        .product(name: "Binary", package: "binary", condition: .when(traits: ["Binary"])),
                                        .product(name: "Text", package: "text", condition: .when(traits: ["Text"])),
                                    ]
                                ),
                            ]
                        )
                        """,
                    file: "Package.swift"
                ),
                .warning
            ).findings
            #expect(findings.isEmpty)
        }

        @Test
        func `an unconditional product dependency of a target behind one trait asks for the condition`() {
            let findings = `Lint.Rule Tests`.`trait conditional product dependency Tests`.findings(
                """
                let package = Package(
                    name: "owner",
                    traits: [.trait(name: "Pattern")],
                    targets: [
                        .target(name: "Owner"),
                        .target(name: "Owner Glob", dependencies: ["Owner", .product(name: "Glob", package: "glob")]),
                    ]
                )
                """,
                gates: ["Owner Glob": ["Pattern"]]
            )
            #expect(findings.count == 1)
            #expect(findings.first?.contains("add `condition: .when(traits: [\"Pattern\"])`") == true)
        }

        @Test
        func `an unconditional product dependency of an ungated target is clean`() {
            let findings = `Lint.Rule Tests`.`trait conditional product dependency Tests`.findings(
                """
                let package = Package(
                    name: "owner",
                    traits: [.trait(name: "Pattern")],
                    targets: [.target(name: "Owner", dependencies: [.product(name: "Glob", package: "glob")])]
                )
                """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a condition on an implied trait keeps the old form while toolchain issue 49 is open`() {
            let findings = `Lint.Rule Tests`.`trait conditional product dependency Tests`.findings(
                """
                let package = Package(
                    name: "owner",
                    traits: [.trait(name: "Full", enabledTraits: ["Pattern"]), .trait(name: "Pattern")],
                    targets: [
                        .target(
                            name: "Owner Glob",
                            dependencies: [.product(name: "Glob", package: "glob", condition: .when(traits: ["Pattern"]))]
                        ),
                    ]
                )
                """
            )
            #expect(findings.count == 1)
            #expect(findings.first?.contains("rule-codes/toolchain-issues#49") == true)
            #expect(findings.first?.contains("`Owner Glob` takes it under `Pattern`") == true)
        }

        @Test
        func `a target behind an implied trait keeps its product dependency unconditional`() {
            let findings = `Lint.Rule Tests`.`trait conditional product dependency Tests`.findings(
                """
                let package = Package(
                    name: "owner",
                    traits: [.trait(name: "Full", enabledTraits: ["Pattern"]), .trait(name: "Pattern")],
                    targets: [.target(name: "Owner Glob", dependencies: [.product(name: "Glob", package: "glob")])]
                )
                """,
                gates: ["Owner Glob": ["Pattern"]]
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `the fix adds the condition to a product dependency on one line`() {
            let fixed = `Lint.Rule Tests`.`trait conditional product dependency Tests`.fixed(
                """
                let package = Package(
                    name: "owner",
                    traits: [.trait(name: "Pattern")],
                    targets: [
                        .target(name: "Owner"),
                        .target(name: "Owner Glob", dependencies: ["Owner", .product(name: "Glob", package: "glob")]),
                    ]
                )
                """,
                gates: ["Owner Glob": ["Pattern"]]
            )
            #expect(
                fixed?.contains(
                    #"["Owner", .product(name: "Glob", package: "glob", condition: .when(traits: ["Pattern"]))]"#
                ) == true
            )
            #expect(
                `Lint.Rule Tests`.`trait conditional product dependency Tests`.findings(
                    fixed ?? "",
                    gates: ["Owner Glob": ["Pattern"]]
                ).isEmpty
            )
        }

        @Test
        func `the fix adds the condition as a new line to a product dependency over several lines`() {
            let fixed = `Lint.Rule Tests`.`trait conditional product dependency Tests`.fixed(
                """
                let package = Package(
                    name: "owner",
                    traits: [.trait(name: "Pattern")],
                    targets: [
                        .target(
                            name: "Owner Glob",
                            dependencies: [
                                .product(
                                    name: "Glob",
                                    package: "glob",
                                ),
                            ]
                        ),
                    ]
                )
                """,
                gates: ["Owner Glob": ["Pattern"]]
            )
            #expect(
                fixed?.contains(
                    "package: \"glob\",\n                    condition: .when(traits: [\"Pattern\"]),\n                ),"
                ) == true
            )
        }

        @Test
        func `the fix joins the traits to a condition on platforms`() {
            let fixed = `Lint.Rule Tests`.`trait conditional product dependency Tests`.fixed(
                """
                let package = Package(
                    name: "owner",
                    traits: [.trait(name: "Pattern")],
                    targets: [
                        .target(
                            name: "Owner Glob",
                            dependencies: [.product(name: "Glob", package: "glob", condition: .when(platforms: [.linux]))]
                        ),
                    ]
                )
                """,
                gates: ["Owner Glob": ["Pattern"]]
            )
            #expect(
                fixed?.contains(#"condition: .when(platforms: [.linux], traits: ["Pattern"])"#) == true
            )
        }

        @Test
        func `the fix names every trait of a target behind either of two traits`() {
            let fixed = `Lint.Rule Tests`.`trait conditional product dependency Tests`.fixed(
                """
                let package = Package(
                    name: "owner",
                    traits: [.trait(name: "Pattern"), .trait(name: "Glob")],
                    targets: [.target(name: "Owner Glob", dependencies: [.product(name: "Glob", package: "glob")])]
                )
                """,
                gates: ["Owner Glob": ["Pattern", "Glob"]]
            )
            #expect(fixed?.contains(#"condition: .when(traits: ["Glob", "Pattern"])"#) == true)
        }

        @Test
        func `the fix leaves a product dependency that an ungated target shares through an accessor`() {
            let manifest = """
                extension Target.Dependency {
                    static var glob: Self { .product(name: "Glob", package: "glob") }
                }
                let package = Package(
                    name: "owner",
                    traits: [.trait(name: "Pattern")],
                    targets: [
                        .target(name: "Owner", dependencies: [.glob]),
                        .target(name: "Owner Glob", dependencies: [.glob]),
                    ]
                )
                """
            let tests = `Lint.Rule Tests`.`trait conditional product dependency Tests`.self
            #expect(tests.findings(manifest, gates: ["Owner Glob": ["Pattern"]]).count == 1)
            #expect(tests.fixed(manifest, gates: ["Owner Glob": ["Pattern"]]) == nil)
        }

        @Test
        func `the fix leaves a target behind an implied trait and a conditioned product dependency`() {
            let fixed = `Lint.Rule Tests`.`trait conditional product dependency Tests`.fixed(
                """
                let package = Package(
                    name: "owner",
                    traits: [.trait(name: "Full", enabledTraits: ["Pattern"]), .trait(name: "Pattern"), .trait(name: "Glob")],
                    targets: [
                        .target(name: "Owner Glob", dependencies: [.product(name: "Glob", package: "glob")]),
                        .target(
                            name: "Owner Pattern",
                            dependencies: [.product(name: "Pattern", package: "pattern", condition: .when(traits: ["Glob"]))]
                        ),
                    ]
                )
                """,
                gates: ["Owner Glob": ["Pattern"], "Owner Pattern": ["Glob"]]
            )
            #expect(fixed == nil)
        }
    }
#endif
