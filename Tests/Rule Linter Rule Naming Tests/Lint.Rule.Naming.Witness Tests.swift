#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite
        struct `Naming.Witness Tests` {
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`Naming.Witness Tests` {
        static let manifest = """
            // swift-tools-version: 6.4
            import PackageDescription
            let package = Package(
                name: "sql",
                dependencies: [.package(url: "https://github.com/rule-codes/iso-9075", branch: "main")],
                targets: [.target(name: "SQL", dependencies: [.product(name: "ISO 9075", package: "iso-9075")])]
            )
            """

        static let upstream = """
            public protocol Statement {
                func execute(_ count: Int) -> Int
                init(queryOutput: Int)
            }
            """

        static func source(conforming: Bool) -> String {
            """
            public struct Runner\(conforming ? ": Statement" : "") {
                public func execute(_ count: Int) -> Int { count }
                public init(queryOutput: Int) {}
            }
            """
        }

        static func findings(conforming: Bool, checkout: Bool) throws(Lint.Source.Fixture.Failure) -> [Diagnostic.Record] {
            var files = [
                "Package.swift": manifest,
                "Sources/SQL/Runner.swift": source(conforming: conforming),
            ]
            if checkout {
                files[".build/checkouts/iso-9075/Package.swift"] = "let package = Package(name: \"iso-9075\")"
                files[".build/checkouts/iso-9075/Sources/ISO 9075/Statement.swift"] = upstream
            }
            let fixture = try Lint.Source.Fixture(files: files)
            let parsed = fixture.parsed("Sources/SQL/Runner.swift")
            return [Lint.Rule.`int public parameter`, Lint.Rule.`compound identifier`].flatMap { rule in
                rule.`sparing witnesses`.observe(parsed, .warning).findings
            }
        }
    }

    extension `Lint.Rule Tests`.`Naming.Witness Tests`.Integration {
        @Test
        func `a witness of a protocol under build checkouts is spared`() throws {
            let findings = try `Lint.Rule Tests`.`Naming.Witness Tests`.findings(conforming: true, checkout: true)
            #expect(findings.isEmpty)
        }

        @Test
        func `the same declarations without the conformance are still reported`() throws {
            let findings = try `Lint.Rule Tests`.`Naming.Witness Tests`.findings(conforming: false, checkout: true)
            #expect(findings.contains { $0.location.line == 2 })
            #expect(findings.contains { $0.location.line == 3 })
        }

        @Test
        func `without the checkout the protocol is unknown and the declarations are reported`() throws {
            let findings = try `Lint.Rule Tests`.`Naming.Witness Tests`.findings(conforming: true, checkout: false)
            #expect(findings.contains { $0.location.line == 2 })
            #expect(findings.contains { $0.location.line == 3 })
        }
    }
#endif
