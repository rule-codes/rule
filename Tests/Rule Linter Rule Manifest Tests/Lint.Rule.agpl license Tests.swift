#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule
    import Rule_Definitions
    import SwiftParser
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    enum `Lint.Rule Tests` {}

    extension `Lint.Rule Tests` {
        @Suite
        struct `agpl license Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }

        @Suite
        struct `commercial license Tests` {
            @Suite struct Unit {}
        }
    }

    extension `Lint.Rule Tests`.`agpl license Tests` {
        static func observe(
            license: Lint.Source.Index.License,
            file: Swift::String = "Package.swift"
        ) -> Lint.Rule.Observation {
            let source = "let package = Package(name: \"Fixture\")"
            var index = Lint.Source.Index.collect(from: Parser.parse(source: source))
            index.license = license
            return Lint.Rule.`agpl license`
                .observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file), index: index), .warning)
        }
    }

    extension `Lint.Rule Tests`.`agpl license Tests`.Unit {
        @Test
        func `the full AGPL 3.0 text is clean without a copyright line of its own`() {
            let license =
                "                    GNU AFFERO GENERAL PUBLIC LICENSE\n                       Version 3, 19 November 2007\n\n"
                + " Copyright (C) 2007 Free Software Foundation, Inc. <https://fsf.org/>\n\n"
                + agpl
                + "\n\n            How to Apply These Terms to Your New Programs\n"
            #expect(`Lint.Rule Tests`.`agpl license Tests`.observe(license: .text(license)).findings.isEmpty)
        }

        @Test
        func `the AGPL terms missing a section are flagged`() {
            let missing = agpl.replacing("13. Remote Network Interaction; Use with the GNU General Public License.", with: "")
            #expect(`Lint.Rule Tests`.`agpl license Tests`.observe(license: .text(missing)).findings.count == 1)
        }

        @Test
        func `a missing license file is flagged`() {
            let findings = `Lint.Rule Tests`.`agpl license Tests`.observe(license: .absent).findings
            #expect(findings.count == 1)
            #expect(findings.first?.message.hasPrefix("[agpl license]:") == true)
        }

        @Test
        func `the Apache License with our own copyright line is flagged`() {
            let apache = "Apache License\nVersion 2.0, January 2004\n\nCopyright 2025 Coen ten Thije Boonkkamp"
            #expect(`Lint.Rule Tests`.`agpl license Tests`.observe(license: .text(apache)).findings.count == 1)
        }

        @Test
        func `an MIT license of our own is flagged`() {
            let mit = "MIT License\n\nCopyright (c) 2026 Swift Institute\n\nPermission is hereby granted"
            #expect(`Lint.Rule Tests`.`agpl license Tests`.observe(license: .text(mit)).findings.count == 1)
        }

        @Test
        func `an AGPL text is not an upstream holder's licence`() {
            #expect(!Manifest.isUpstream(.text(agpl)))
        }
    }

    extension `Lint.Rule Tests`.`agpl license Tests`.`Edge Case` {
        @Test
        func `reflowed and emphasised text is still the AGPL text`() {
            let reflowed = "# GNU Affero General Public License\n\n**" + agpl.split(separator: "\n").joined(separator: " ") + "**"
            #expect(`Lint.Rule Tests`.`agpl license Tests`.observe(license: .text(reflowed)).findings.isEmpty)
        }

        @Test
        func `a nested manifest and an unread license are not observed`() {
            let nested = `Lint.Rule Tests`.`agpl license Tests`.observe(license: .absent, file: "Runner/Package.swift")
            #expect(nested.applicability == .inapplicable)
            let unread = `Lint.Rule Tests`.`agpl license Tests`.observe(license: .unread)
            #expect(unread.applicability == .inapplicable)
        }

        @Test
        func `a source file is not observed`() {
            let source = `Lint.Rule Tests`.`agpl license Tests`.observe(license: .absent, file: "Sources/Fixture/Fixture.swift")
            #expect(source.applicability == .inapplicable)
        }

        @Test
        func `a licence naming an upstream holder is exempt`() {
            let pointFree = "MIT License\n\nCopyright (c) 2025 Point-Free, Inc.\n\nPermission is hereby granted"
            #expect(`Lint.Rule Tests`.`agpl license Tests`.observe(license: .text(pointFree)).findings.isEmpty)
            let asn1 = "Apache License\nVersion 2.0, January 2004\n\nCopyright 2022 The SwiftASN1 Project"
            #expect(`Lint.Rule Tests`.`agpl license Tests`.observe(license: .text(asn1)).findings.isEmpty)
        }

        @Test
        func `a licence naming our own holders is not exempt`() {
            for holder in ["Coen ten Thije Boonkkamp", "Swift Institute"] {
                let mit = "MIT License\n\nCopyright (c) 2025-2026 \(holder)\n\nPermission is hereby granted"
                #expect(`Lint.Rule Tests`.`agpl license Tests`.observe(license: .text(mit)).findings.count == 1)
            }
        }

        @Test
        func `the licence author's own copyright is not an upstream holder`() {
            let author = "GNU Affero General Public License\n\n_Copyright © 2007 Free Software Foundation, Inc._"
            #expect(`Lint.Rule Tests`.`agpl license Tests`.observe(license: .text(author)).findings.count == 1)
        }

        @Test
        func `a copyright line without a holder is not an exemption`() {
            let bare = "Copyright (c) 2026\n\nAll rights reserved."
            #expect(`Lint.Rule Tests`.`agpl license Tests`.observe(license: .text(bare)).findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`commercial license Tests` {
        static func observe(
            documents: Swift::Set<Swift::String>,
            license: Lint.Source.Index.License = .text(agpl),
            file: Swift::String = "Package.swift"
        ) -> Lint.Rule.Observation {
            let source = "let package = Package(name: \"Fixture\")"
            var index = Lint.Source.Index.collect(from: Parser.parse(source: source))
            index.license = license
            index.documents = documents
            return Lint.Rule.`commercial license`
                .observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file), index: index), .warning)
        }
    }

    extension `Lint.Rule Tests`.`commercial license Tests`.Unit {
        @Test
        func `a package with LICENSE-COMMERCIAL.md at its root is clean`() {
            let observation = `Lint.Rule Tests`.`commercial license Tests`.observe(
                documents: ["README.md", "LICENSE.md", "LICENSE-COMMERCIAL.md"]
            )
            #expect(observation.findings.isEmpty)
        }

        @Test
        func `a package without it is flagged once`() {
            let findings = `Lint.Rule Tests`.`commercial license Tests`.observe(documents: ["README.md", "LICENSE.md"]).findings
            #expect(findings.count == 1)
            #expect(findings.first?.message.hasPrefix("[commercial license]:") == true)
        }

        @Test
        func `the file in a nested folder does not count`() {
            let observation = `Lint.Rule Tests`.`commercial license Tests`.observe(
                documents: ["LICENSE.md", "Docs/LICENSE-COMMERCIAL.md"]
            )
            #expect(observation.findings.count == 1)
        }

        @Test
        func `an unread package and a nested manifest are not observed`() {
            #expect(`Lint.Rule Tests`.`commercial license Tests`.observe(documents: [], license: .unread).applicability == .inapplicable)
            let nested = `Lint.Rule Tests`.`commercial license Tests`.observe(documents: [], file: "Runner/Package.swift")
            #expect(nested.applicability == .inapplicable)
        }

        @Test
        func `the licence files are not stray prose`() {
            #expect(Rule::Rule.Markdown.stray(["README.md", "LICENSE.md", "LICENSE-COMMERCIAL.md", "NOTICE.md"]).isEmpty)
            #expect(Rule::Rule.Markdown.stray(["Docs/NOTICE.md"]) == ["Docs/NOTICE.md"])
        }
    }

    extension `Lint.Rule Tests`.`agpl license Tests`.`Edge Case` {
        @Test(arguments: [Lint.Rule.`agpl license in private repository`, Lint.Rule.`commercial license in private repository`])
        func `a private repository with no licence file has no licence finding`(rule: Lint.Rule) {
            let source = "let package = Package(name: \"Fixture\")"
            var index = Lint.Source.Index.collect(from: Parser.parse(source: source))
            index.license = .absent
            let observation = rule.observe(Lint.Source.parsed(from: source, file: "Package.swift", index: index), .error)
            #expect(observation.findings.isEmpty)
        }

        @Test(arguments: [Lint.Rule.`agpl license`, Lint.Rule.`commercial license`])
        func `a public repository with no licence file keeps its licence finding`(rule: Lint.Rule) {
            let source = "let package = Package(name: \"Fixture\")"
            var index = Lint.Source.Index.collect(from: Parser.parse(source: source))
            index.license = .absent
            let observation = rule.observe(Lint.Source.parsed(from: source, file: "Package.swift", index: index), .error)
            #expect(observation.findings.count == 1)
        }
    }
#endif
