#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Linter_Rule_Product
    import Testing
    import Text

    extension `Lint.Rule Tests` {
        @Suite
        struct `nested package Tests` {
            @Test
            func `a leaf without a heavy package and with a stray name gives two findings`() {
                let findings = Lint.Rule.`nested package`.findings(
                    """
                    let package = Package(
                        name: "app",
                        dependencies: [.package(name: "nl.census", path: "..")],
                        targets: [.target(name: "NL Census App", dependencies: [.product(name: "NL Census", package: "nl.census")])]
                    )
                    """,
                    at: "app/Package.swift"
                )
                #expect(findings.count == 2)
                #expect(findings.last?.message.contains("`nl-census-app`") == true)
            }

            @Test
            func `an instance tool leaf with a driver is clean`() {
                let findings = Lint.Rule.`nested package`.findings(
                    """
                    let package = Package(
                        name: "nl-census-cli",
                        dependencies: [
                            .package(name: "nl.census", path: ".."),
                            .package(url: "https://github.com/rule-codes/sqlite", branch: "main"),
                        ],
                        targets: [.executableTarget(name: "NL Census Tool")]
                    )
                    """,
                    at: "nl-census-cli/Package.swift"
                )
                #expect(findings.isEmpty)
            }

            func findings(checkouts: [Swift::String: Swift::String]) throws -> [Diagnostic.Record] {
                let leaf = """
                    let package = Package(
                        name: "census-server",
                        dependencies: [
                            .package(name: "census", path: ".."),
                            .package(url: "https://github.com/rule-codes/postgresql", branch: "main"),
                            .package(url: "https://github.com/rule-law/nl.census", branch: "main"),
                        ],
                        targets: [.target(name: "Census Server", dependencies: [.product(name: "PostgreSQL", package: "postgresql")])]
                    )
                    """
                var files = ["census/census-server/Package.swift": leaf]
                for (identity, manifest) in checkouts { files[identity + "/Package.swift"] = manifest }
                let fixture = try Lint.Source.Fixture(files: files)
                let parsed = Lint.Source.parsed(
                    from: leaf,
                    file: Lint.Source.Name(fixture.root + "/census/census-server/Package.swift"),
                    path: Path::Path(stringLiteral: "census-server/Package.swift")
                )
                return Lint.Rule.`nested package`.observe(parsed, .warning).findings
            }

            @Test
            func `a leaf naming a repository that depends on its root is flagged`() throws {
                let findings = try findings(checkouts: [
                    "nl.census": "let package = Package(name: \"nl.census\", dependencies: [.package(url: \"https://github.com/rule-codes/census\", branch: \"main\")])",
                    "postgresql": "let package = Package(name: \"postgresql\")",
                ])
                #expect(findings.count == 1)
                #expect(findings.first?.location.line == 6)
                #expect(findings.first?.message.contains("`nl.census` depends on `census`") == true)
            }

            @Test
            func `a leaf whose dependencies do not depend on its root, or are not checked out, is clean`() throws {
                #expect(try findings(checkouts: ["nl.census": "let package = Package(name: \"nl.census\")"]).isEmpty)
                #expect(try findings(checkouts: [:]).isEmpty)
            }
        }
    }
#endif
