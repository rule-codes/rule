#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Scope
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

        static let library = ".library(name: \"Glob\", targets: [\"Glob\"])"
        static let both = library + ", .library(name: \"Glob Test Support\", targets: [\"Glob Test Support\"])"

        static func findings(upstream products: Swift::String, exports: Swift::String) throws -> [Diagnostic.Record] {
            let folder = try Lint.Source.Fixture.temporary(prefix: "test-support-dependency-tests-")
            defer { Lint.Source.Fixture.remove(folder) }
            let manifest = """
                let package = Package(
                    name: "swift-owner",
                    dependencies: [.package(url: "https://github.com/swift-foundations/swift-glob", branch: "main")],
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
            let path = folder + "/owner/Package.swift"
            let checkout = folder + "/owner/.build/checkouts/swift-glob"
            try Lint.Source.Fixture.write(manifest, to: path)
            try Lint.Source.Fixture.write(
                "let package = Package(name: \"swift-glob\", products: [\(products)], targets: ["
                    + ".target(name: \"Glob\"), .target(name: \"Glob Test Support\", dependencies: [\"Glob\"])])",
                to: checkout + "/Package.swift"
            )
            try Lint.Source.Fixture.write(exports, to: checkout + "/Sources/Glob Test Support/exports.swift")
            let parsed = Lint.Source.parsed(
                from: Lint.Rule.Scope.File.text(at: path) ?? "",
                file: Lint.Source.Name(path),
                path: Path::Path(stringLiteral: "Package.swift")
            )
            return Lint.Rule.`test support dependency`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`test support dependency Tests`.Unit {
        @Test
        func `a library product that a Test Support product gives is flagged at the edge`() throws {
            let findings = try `Lint.Rule Tests`.`test support dependency Tests`.findings(
                upstream: `Lint.Rule Tests`.`test support dependency Tests`.both,
                exports: "@_exported public import Glob"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.location.line == 10)
            #expect(findings.first?.message.contains("take `Glob Test Support` of `swift-glob`") == true)
        }

        @Test
        func `a library product of a package without Test Support is clean`() throws {
            let findings = try `Lint.Rule Tests`.`test support dependency Tests`.findings(
                upstream: `Lint.Rule Tests`.`test support dependency Tests`.library,
                exports: ""
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a library product whose module no Test Support product re-exports is clean`() throws {
            let findings = try `Lint.Rule Tests`.`test support dependency Tests`.findings(
                upstream: `Lint.Rule Tests`.`test support dependency Tests`.both,
                exports: "public import Glob"
            )
            #expect(findings.isEmpty)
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
