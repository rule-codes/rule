#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Architecture

    extension `Lint.Rule Tests` {
        @Suite
        struct `exported target Tests` {
            @Suite struct Unit {}
        }
    }

    extension `Lint.Rule Tests`.`exported target Tests`.Unit {
        @Test
        func `a root target that re-exports a part target of its package is found`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": """
                let package = Package(
                    name: "iec-61966",
                    targets: [
                        .target(name: "IEC 61966 2-1", dependencies: [.product(name: "IEC", package: "iec")]),
                        .target(name: "IEC 61966", dependencies: [.target(name: "IEC 61966 2-1")]),
                    ]
                )
                """,
                "Sources/IEC 61966/exports.swift": "@_exported public import IEC\n@_exported public import IEC_61966_2_1",
                "Sources/IEC 61966/IEC.61966.swift": "extension IEC {\n    public enum `61966` {}\n}",
                "Sources/IEC 61966 2-1/SRGB.swift": "extension IEC.`61966` {\n    public struct SRGB {}\n}",
            ])
            let findings = Lint.Rule.`exported target`.observe(fixture.parsed("Sources/IEC 61966/exports.swift"), .warning)
                .findings
            #expect(findings.count == 1)
            #expect(findings.first?.location.line == 2)
            #expect(findings.first?.message.contains("`IEC 61966` re-exports `IEC 61966 2-1`") == true)
        }

        @Test
        func `a re-export of a module of another package is clean`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": """
                let package = Package(
                    name: "owner",
                    targets: [.target(name: "Owner", dependencies: [.product(name: "Other Part", package: "other")])]
                )
                """,
                "Sources/Owner/exports.swift": "@_exported public import Other_Part",
                "Sources/Owner/Owner.swift": "public enum Owner {}",
            ])
            let observation = Lint.Rule.`exported target`.observe(fixture.parsed("Sources/Owner/exports.swift"), .warning)
            #expect(observation.findings.isEmpty)
            #expect(observation.applicability == .applicable)
        }

        @Test
        func `a root target that re-exports nothing of its package, with parts that re-export the root, is clean`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": """
                let package = Package(
                    name: "iso-9075",
                    targets: [
                        .target(name: "ISO 9075", dependencies: [.product(name: "ISO", package: "iso")]),
                        .target(name: "ISO 9075 Call-Level Interface", dependencies: [.target(name: "ISO 9075")]),
                        .target(name: "ISO 9075 Information Schema", dependencies: [.target(name: "ISO 9075")]),
                        .testTarget(name: "ISO 9075 Tests", dependencies: [.target(name: "ISO 9075")]),
                    ]
                )
                """,
                "Sources/ISO 9075/exports.swift": "@_exported public import ISO",
                "Sources/ISO 9075/ISO.9075.swift": "extension ISO {\n    public enum `9075` {}\n}",
                "Sources/ISO 9075 Call-Level Interface/exports.swift": "#if Interface\n    @_exported public import ISO_9075\n#endif",
                "Sources/ISO 9075 Information Schema/exports.swift": "@_exported public import ISO_9075",
                "Tests/ISO 9075 Tests/exports.swift": "@_exported public import ISO_9075_Information_Schema",
            ])
            let rule = Lint.Rule.`exported target`
            for file in [
                "Sources/ISO 9075/exports.swift",
                "Sources/ISO 9075 Call-Level Interface/exports.swift",
                "Sources/ISO 9075 Information Schema/exports.swift",
            ] {
                #expect(rule.observe(fixture.parsed(file), .warning).findings.isEmpty, "\(file)")
            }
            #expect(rule.observe(fixture.parsed("Tests/ISO 9075 Tests/exports.swift"), .warning).applicability == .inapplicable)
        }

        @Test
        func `a part target that re-exports a sibling part is left to exported import, and a root's conditional re-export is found`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": """
                let package = Package(
                    name: "owner",
                    targets: [
                        .target(name: "Owner"),
                        .target(name: "Owner Glob", dependencies: ["Owner"]),
                        .target(name: "Owner Path", dependencies: ["Owner Glob"]),
                    ]
                )
                """,
                "Sources/Owner/Owner.swift": "public enum Owner {}",
                "Sources/Owner/exports.swift": "#if Glob\n@_exported public import Owner_Glob\n#endif",
                "Sources/Owner Glob/Owner.Glob.swift": "extension Owner {\n    public enum Glob {}\n}",
                "Sources/Owner Path/exports.swift": "@_exported public import Owner_Glob\n@_exported public import Owner",
            ])
            let rule = Lint.Rule.`exported target`
            #expect(rule.observe(fixture.parsed("Sources/Owner Path/exports.swift"), .warning).findings.isEmpty)
            let root = rule.observe(fixture.parsed("Sources/Owner/exports.swift"), .warning).findings
            #expect(root.count == 1)
            #expect(root.first?.message.contains("`Owner` re-exports `Owner Glob`") == true)
        }
    }
#endif
