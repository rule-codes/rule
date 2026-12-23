#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `canonical settings tail Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`canonical settings tail Tests` {
        static func observation(
            _ source: Swift::String,
            file: Swift::String = "Package.swift"
        ) -> Lint.Rule.Observation {
            Lint.Rule.`canonical settings tail`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning)
        }
    }

    extension `Lint.Rule Tests`.`canonical settings tail Tests`.Unit {
        @Test
        func `the canonical tail is clean`() {
            let observation = `Lint.Rule Tests`.`canonical settings tail Tests`.observation(
                "let package = Package(name: \"Fixture\")\n\n" + manifestCanonicalSettingsTail
            )
            #expect(observation.findings.isEmpty)
        }

        @Test
        func `a manifest without a tail is flagged`() {
            let observation = `Lint.Rule Tests`.`canonical settings tail Tests`.observation(
                "let package = Package(name: \"Fixture\")\n"
            )
            #expect(observation.findings.count == 1)
            #expect(observation.findings[0].message.hasPrefix("[canonical settings tail] [PACKAGE-SETTINGS-TAIL]:"))
            #expect(observation.findings[0].message.contains("must end with"))
        }
    }

    extension `Lint.Rule Tests`.`canonical settings tail Tests`.`Edge Case` {
        @Test
        func `indentation differences are not drift`() {
            let reindented = manifestCanonicalSettingsTail.replacing("    ", with: "  ")
            let observation = `Lint.Rule Tests`.`canonical settings tail Tests`.observation(
                "let package = Package(name: \"Fixture\")\n" + reindented
            )
            #expect(observation.findings.isEmpty)
        }

        @Test
        func `a tail missing warnings as errors is drift`() {
            let drifted = manifestCanonicalSettingsTail.replacing("        .treatAllWarnings(as: .error),\n", with: "")
            let observation = `Lint.Rule Tests`.`canonical settings tail Tests`.observation(
                "let package = Package(name: \"Fixture\")\n\n" + drifted
            )
            #expect(observation.findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`canonical settings tail Tests`.Integration {
        @Test
        func `code after the tail is drift`() {
            let observation = `Lint.Rule Tests`.`canonical settings tail Tests`.observation(
                "let package = Package(name: \"Fixture\")\n" + manifestCanonicalSettingsTail + "let extra = 1\n",
                file: "Package@swift-6.4.swift"
            )
            #expect(observation.findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`canonical settings tail Tests`.Integration {
        static func repair(_ source: Swift::String) -> Lint.Rule.Repair.Proposal {
            Lint.Rule.`canonical settings tail`.repair(Lint.Source.parsed(from: source, file: "Package.swift"))
        }

        @Test
        func `repair replaces a drifted tail with the canonical one`() {
            let proposal = Self.repair(
                "let package = Package(name: \"Fixture\")\n\nfor target in package.targets {\n    target.swiftSettings = []\n}\n"
            )
            guard case .edits(let edits) = proposal, case .rewrite(_, let contents) = edits.first else {
                Issue.record("expected a rewrite, got \(proposal)")
                return
            }
            #expect(contents == "let package = Package(name: \"Fixture\")\n\n" + manifestCanonicalSettingsTail)
            #expect(`Lint.Rule Tests`.`canonical settings tail Tests`.observation(contents).findings.isEmpty)
        }

        @Test
        func `repair appends the tail to a manifest without one`() {
            let proposal = Self.repair("let package = Package(name: \"Fixture\")\n\n\n")
            guard case .edits(let edits) = proposal, case .rewrite(_, let contents) = edits.first else {
                Issue.record("expected a rewrite, got \(proposal)")
                return
            }
            #expect(contents == "let package = Package(name: \"Fixture\")\n\n" + manifestCanonicalSettingsTail)
        }

        @Test
        func `repair leaves a canonical manifest unchanged`() {
            #expect(Self.repair("let package = Package(name: \"Fixture\")\n\n" + manifestCanonicalSettingsTail) == .unchanged)
        }

        @Test
        func `repair refuses when code follows the loop`() {
            let proposal = Self.repair(
                "let package = Package(name: \"Fixture\")\nfor target in package.targets {\n}\nlet extra = 1\n"
            )
            guard case .refused = proposal else {
                Issue.record("expected a refusal, got \(proposal)")
                return
            }
        }
    }

    extension `Lint.Rule Tests`.`canonical settings tail Tests`.`Edge Case` {
        @Test
        func `repair leaves non-manifest files unchanged`() {
            let proposal = Lint.Rule.`canonical settings tail`.repair(
                Lint.Source.parsed(from: "struct Value {}\n", file: "Sources/Fixture/Value.swift")
            )
            #expect(proposal == .unchanged)
        }
    }

    extension `Lint.Rule Tests`.`canonical settings tail Tests`.Integration {
        @Test
        func `a tail with a define is not repaired, because a source may read it`() {
            let tail = manifestCanonicalSettingsTail.replacing(
                "        .treatAllWarnings(as: .error),\n",
                with: "        .define(\"SYNCHRONIZATION_AVAILABLE\", .when(platforms: [.macOS, .linux])),\n"
                    + "        .treatAllWarnings(as: .error),\n"
            )
            let proposal = Self.repair("let package = Package(name: \"Fixture\")\n\n" + tail)
            guard case .refused = proposal else {
                Issue.record("expected a refusal, got \(proposal)")
                return
            }
        }

        @Test
        func `a tail with an experimental feature is not repaired, because the code may use it`() {
            let tail = manifestCanonicalSettingsTail.replacing(
                "        .treatAllWarnings(as: .error),\n",
                with: "        .enableExperimentalFeature(\"RawLayout\"),\n        .treatAllWarnings(as: .error),\n"
            )
            let proposal = Self.repair("let package = Package(name: \"Fixture\")\n\n" + tail)
            guard case .refused = proposal else {
                Issue.record("expected a refusal, got \(proposal)")
                return
            }
        }

        @Test
        func `a tail that lacks a feature is still repaired`() {
            let drifted = manifestCanonicalSettingsTail.replacing("        .treatAllWarnings(as: .error),\n", with: "")
            let proposal = Self.repair("let package = Package(name: \"Fixture\")\n\n" + drifted)
            guard case .edits = proposal else {
                Issue.record("expected edits, got \(proposal)")
                return
            }
        }
    }

    extension `Lint.Rule Tests`.`canonical settings tail Tests`.`Edge Case` {
        static let warning: Swift::String = """
            // rule-codes/toolchain-issues#104: an import is reported as unused.
            for target in package.targets where ["A B", "C"].contains(target.name) {
                target.swiftSettings =
                    (target.swiftSettings ?? []) + [.treatWarning("UnusedImportAccess", as: .warning)]
            }

            """

        static func manifest(_ block: Swift::String) -> Swift::String {
            "let package = Package(name: \"Fixture\")\n\n" + manifestCanonicalSettingsTail + "\n" + block
        }

        @Test
        func `warning blocks that name their issues are clean`() {
            let observation = `Lint.Rule Tests`.`canonical settings tail Tests`.observation(
                Self.manifest(Self.warning + "\n" + Self.warning.replacing("#104", with: "#105"))
            )
            #expect(observation.findings.isEmpty)
        }

        @Test(arguments: [
            ("// rule-codes/toolchain-issues#104: an import is reported as unused.\n", ""),
            ("#104", "#"),
            (".contains(target.name)", ".contains(target.type)"),
            ("as: .warning", "as: .error"),
            ("target.swiftSettings =\n", "target.cSettings = []\n        target.swiftSettings =\n"),
        ])
        func `any other block after the tail is drift`(part: Swift::String, replacement: Swift::String) {
            let block = Self.warning.replacing(part, with: replacement)
            #expect(block != Self.warning)
            let observation = `Lint.Rule Tests`.`canonical settings tail Tests`.observation(Self.manifest(block))
            #expect(observation.findings.count == 1)
        }

        @Test
        func `code after a warning block is drift`() {
            let observation = `Lint.Rule Tests`.`canonical settings tail Tests`.observation(
                Self.manifest(Self.warning + "let extra = 1\n")
            )
            #expect(observation.findings.count == 1)
        }

        @Test
        func `repair does not drop a warning block`() {
            let drifted = Self.manifest(Self.warning)
                .replacing("        .treatAllWarnings(as: .error),\n", with: "")
            for source in [drifted, "let package = Package(name: \"Fixture\")\n\n" + Self.warning] {
                let proposal = `Lint.Rule Tests`.`canonical settings tail Tests`.Integration.repair(source)
                guard case .refused = proposal else {
                    Issue.record("expected a refusal, got \(proposal)")
                    return
                }
            }
        }
    }
#endif
