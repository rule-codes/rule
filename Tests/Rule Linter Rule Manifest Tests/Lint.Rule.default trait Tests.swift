#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `default trait Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`default trait Tests` {
        static func observation(
            _ source: Swift::String,
            file: Swift::String = "Package.swift"
        ) -> Lint.Rule.Observation {
            Lint.Rule.`default trait`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning)
        }
    }

    extension `Lint.Rule Tests`.`default trait Tests`.Unit {
        @Test
        func `a default trait declaration is flagged`() {
            let observation = `Lint.Rule Tests`.`default trait Tests`.observation(
                """
                let package = Package(
                    name: "Fixture",
                    traits: [
                        .trait(name: "Parser"),
                        .default(enabledTraits: ["Parser"]),
                    ]
                )
                """
            )
            #expect(observation.coverage == .measured)
            #expect(observation.findings.count == 1)
            #expect(observation.findings[0].message.hasPrefix("[default trait] [PACKAGE-DEFAULT-TRAIT]:"))
        }

        @Test
        func `traits without a default are clean`() {
            let observation = `Lint.Rule Tests`.`default trait Tests`.observation(
                "let package = Package(name: \"Fixture\", traits: [.trait(name: \"Parser\")])"
            )
            #expect(observation.findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`default trait Tests`.`Edge Case` {
        @Test
        func `requesting a dependency's defaults is not a declaration`() {
            let observation = `Lint.Rule Tests`.`default trait Tests`.observation(
                """
                let package = Package(
                    name: "Fixture",
                    dependencies: [
                        .package(url: "https://github.com/rule-codes/manifest.git", branch: "main", traits: [.defaults, "Parser"]),
                    ]
                )
                """
            )
            #expect(observation.findings.isEmpty)
        }

        @Test
        func `non-manifest files are inapplicable`() {
            let observation = `Lint.Rule Tests`.`default trait Tests`.observation(
                "let trait = Trait.default(enabledTraits: [\"Parser\"])",
                file: "Sources/Fixture/Fixture.swift"
            )
            #expect(observation.findings.isEmpty)
            #expect(observation.applicability == .inapplicable)
        }
    }

    extension `Lint.Rule Tests`.`default trait Tests`.Integration {
        @Test
        func `a default trait in a versioned manifest is flagged`() {
            let observation = `Lint.Rule Tests`.`default trait Tests`.observation(
                "let traits: Set<Trait> = [.default(enabledTraits: [])]",
                file: "Package@swift-6.4.swift"
            )
            #expect(observation.findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`default trait Tests` {
        static let upstreamManifest = """
            let package = Package(
                name: "Fixture",
                traits: [
                    "Clocks",
                    "Foundation",
                    .default(enabledTraits: [
                        "Clocks", "Foundation",
                    ]),
                ]
            )
            """
    }

    extension `Lint.Rule Tests`.`default trait Tests`.Unit {
        @Test
        func `a fork's default that enables its upstream's traits is clean`() {
            let source = Lint.Source.parsed(from: `Lint.Rule Tests`.`default trait Tests`.upstreamManifest, file: "Package.swift")
            let observation = Lint.Rule.`default trait`(upstream: ["Foundation", "Clocks"]).observe(source, .warning)
            #expect(observation.findings.isEmpty)
        }

        @Test
        func `a fork's default that differs from its upstream's is flagged and names the upstream's traits`() {
            let source = Lint.Source.parsed(from: `Lint.Rule Tests`.`default trait Tests`.upstreamManifest, file: "Package.swift")
            let observation = Lint.Rule.`default trait`(upstream: ["Clocks"]).observe(source, .warning)
            #expect(observation.findings.count == 1)
            #expect(observation.findings.first?.message.hasSuffix("its upstream's default traits: [\"Clocks\"].") == true)
        }

        @Test
        func `the defaults of a manifest are the traits its default enables`() {
            #expect(Manifest.defaults(in: `Lint.Rule Tests`.`default trait Tests`.upstreamManifest) == ["Clocks", "Foundation"])
        }
    }

    extension `Lint.Rule Tests`.`default trait Tests`.`Edge Case` {
        @Test
        func `with no upstream defaults known a fork is held to the rule`() {
            let source = Lint.Source.parsed(from: `Lint.Rule Tests`.`default trait Tests`.upstreamManifest, file: "Package.swift")
            #expect(Lint.Rule.`default trait`(upstream: nil).observe(source, .warning).findings.count == 1)
        }

        @Test
        func `a default the fork computes is flagged even when the upstream's traits are known`() {
            let source = Lint.Source.parsed(
                from: "let traits: Set<Trait> = [.default(enabledTraits: Set(names))]",
                file: "Package.swift"
            )
            #expect(Lint.Rule.`default trait`(upstream: ["Clocks"]).observe(source, .warning).findings.count == 1)
        }

        @Test
        func `a manifest with no default has no defaults`() {
            #expect(Manifest.defaults(in: "let package = Package(name: \"Fixture\", traits: [\"Clocks\"])") == nil)
        }

        @Test
        func `the fork variant's controls hold`() {
            let rule = Lint.Rule.`default trait`(upstream: ["Clocks", "Foundation"])
            for control in rule.controls {
                let observation = rule.observe(Lint.Source.parsed(from: control.source, file: Lint.Source.Name(control.path.underlying)), .warning)
                switch control.expectation {
                case .clean: #expect(observation.findings.isEmpty)
                case .findings(let count): #expect(observation.findings.count == count)
                }
            }
        }
    }
#endif
