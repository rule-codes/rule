#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `canonical settings tail in fork Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`canonical settings tail in fork Tests` {
        static let package = "let package = Package(name: \"Fixture\")\n\n"

        static let upstream = """
            for target in package.targets where target.type == .test {
                target.swiftSettings =
                    (target.swiftSettings ?? []) + [
                        .enableUpcomingFeature("ExistentialAny"),
                        .enableUpcomingFeature("ImmutableWeakCaptures"),
                    ]
            }

            """

        static func observation(_ source: Swift::String, fork: Swift::Bool = true) -> Lint.Rule.Observation {
            let rule = fork ? Lint.Rule.`canonical settings tail in fork` : Lint.Rule.`canonical settings tail`
            return rule.observe(Lint.Source.parsed(from: source, file: "Package.swift"), .warning)
        }

        static func repair(_ source: Swift::String) -> Lint.Rule.Repair.Proposal {
            Lint.Rule.`canonical settings tail in fork`.repair(Lint.Source.parsed(from: source, file: "Package.swift"))
        }
    }

    extension `Lint.Rule Tests`.`canonical settings tail in fork Tests`.Unit {
        @Test
        func `each control yields its finding count`() {
            for control in Lint.Rule.`canonical settings tail in fork`.controls {
                let parsed = Lint.Source.parsed(from: control.source, file: Lint.Source.Name(control.path.underlying))
                #expect(
                    Lint.Rule.`canonical settings tail in fork`.observe(parsed, .warning).findings.count
                        == control.expectation.count,
                    "control \(control.id.underlying)"
                )
            }
        }

        @Test
        func `the fleet's loop and the upstream's test loop are clean in a fork`() {
            let source =
                `Lint.Rule Tests`.`canonical settings tail in fork Tests`.package + manifestCanonicalSettingsTailFork + "\n" + `Lint.Rule Tests`.`canonical settings tail in fork Tests`.upstream
            #expect(`Lint.Rule Tests`.`canonical settings tail in fork Tests`.observation(source).findings.isEmpty)
            #expect(`Lint.Rule Tests`.`canonical settings tail in fork Tests`.observation(source, fork: false).findings.count == 1)
        }

        @Test
        func `the upstream's loop over macro and test targets is clean in a fork`() {
            let loop = `Lint.Rule Tests`.`canonical settings tail in fork Tests`.upstream.replacing("target.type == .test", with: "[.macro, .test].contains(target.type)")
            let source = `Lint.Rule Tests`.`canonical settings tail in fork Tests`.package + manifestCanonicalSettingsTailFork + "\n" + loop
            #expect(`Lint.Rule Tests`.`canonical settings tail in fork Tests`.observation(source).findings.isEmpty)
        }

        @Test
        func `the canonical tail of the fleet is drift in a fork`() {
            let source = `Lint.Rule Tests`.`canonical settings tail in fork Tests`.package + manifestCanonicalSettingsTail
            #expect(`Lint.Rule Tests`.`canonical settings tail in fork Tests`.observation(source).findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`canonical settings tail in fork Tests`.`Edge Case` {
        @Test
        func `a second loop that sets more than settings is drift`() {
            let loop = `Lint.Rule Tests`.`canonical settings tail in fork Tests`.upstream.replacing(
                "        ]\n}",
                with: "        ]\n    target.dependencies = []\n}"
            )
            let source = `Lint.Rule Tests`.`canonical settings tail in fork Tests`.package + manifestCanonicalSettingsTailFork + "\n" + loop
            #expect(`Lint.Rule Tests`.`canonical settings tail in fork Tests`.observation(source).findings.count == 1)
        }

        @Test
        func `code after the upstream's loop is drift`() {
            let source =
                `Lint.Rule Tests`.`canonical settings tail in fork Tests`.package + manifestCanonicalSettingsTailFork + "\n" + `Lint.Rule Tests`.`canonical settings tail in fork Tests`.upstream
                + "let extra = 1\n"
            #expect(`Lint.Rule Tests`.`canonical settings tail in fork Tests`.observation(source).findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`canonical settings tail in fork Tests`.Integration {
        @Test
        func `repair rewrites the fleet's loop and keeps the upstream's`() {
            let drifted = manifestCanonicalSettingsTailFork.replacing("        .treatAllWarnings(as: .error),\n", with: "")
            let proposal = `Lint.Rule Tests`.`canonical settings tail in fork Tests`.repair(
                `Lint.Rule Tests`.`canonical settings tail in fork Tests`.package + drifted + "\n" + `Lint.Rule Tests`.`canonical settings tail in fork Tests`.upstream
            )
            guard case .edits(let edits) = proposal, case .rewrite(_, let contents) = edits.first else {
                Issue.record("expected a rewrite, got \(proposal)")
                return
            }
            #expect(
                contents == `Lint.Rule Tests`.`canonical settings tail in fork Tests`.package + manifestCanonicalSettingsTailFork + "\n"
                    + `Lint.Rule Tests`.`canonical settings tail in fork Tests`.upstream
            )
            #expect(`Lint.Rule Tests`.`canonical settings tail in fork Tests`.observation(contents).findings.isEmpty)
        }

        @Test
        func `repair leaves a fork's two loops unchanged`() {
            let source =
                `Lint.Rule Tests`.`canonical settings tail in fork Tests`.package + manifestCanonicalSettingsTailFork + "\n" + `Lint.Rule Tests`.`canonical settings tail in fork Tests`.upstream
            #expect(`Lint.Rule Tests`.`canonical settings tail in fork Tests`.repair(source) == .unchanged)
        }
    }
#endif
