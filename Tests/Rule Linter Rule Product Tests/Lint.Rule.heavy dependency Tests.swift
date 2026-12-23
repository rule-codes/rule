#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing
    import Text

    extension `Lint.Rule Tests` {
        @Suite
        struct `heavy dependency Tests` {
            @Test
            func `a driver, a server bridge and a system library in a root are flagged`() {
                let findings = Lint.Rule.`heavy dependency`.findings(
                    """
                    let package = Package(
                        name: "census",
                        targets: [
                            .target(name: "Census Store", dependencies: [.product(name: "SQLite", package: "sqlite")]),
                            .target(name: "Census Site", dependencies: [.product(name: "HTTP Server Hummingbird", package: "http-server")]),
                            .systemLibrary(name: "CSQLite"),
                            .target(name: "Census", dependencies: [.product(name: "SQL", package: "sql")]),
                            .testTarget(name: "Census Store Tests", dependencies: [.product(name: "SQLite", package: "sqlite")]),
                        ]
                    )
                    """,
                    at: "Package.swift"
                )
                #expect(findings.map(\.location.line) == [4, 5, 6])
                #expect(findings.first?.message.contains("`Census Store` links `SQLite` of `sqlite`") == true)
            }

            @Test
            func `a leaf is not judged`() {
                let observation = Lint.Rule.`heavy dependency`.observation(
                    """
                    let package = Package(
                        name: "census-server",
                        dependencies: [.package(name: "census", path: "..")],
                        targets: [.target(name: "Census Server", dependencies: [.product(name: "PostgreSQL", package: "postgresql")])]
                    )
                    """,
                    at: "census-server/Package.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `test support in a shipped root target is flagged, in a test support target it is not`() {
                let findings = Lint.Rule.`heavy dependency`.findings(
                    """
                    let package = Package(
                        name: "nl.census",
                        targets: [
                            .target(name: "NL Census", dependencies: [.product(name: "Census Test Support", package: "census")]),
                            .target(name: "NL Census Site", dependencies: ["NL Census Test Support"]),
                            .target(name: "NL Census Test Support", dependencies: [.product(name: "Census Test Support", package: "census")]),
                            .testTarget(name: "NL Census Tests", dependencies: ["NL Census Test Support"]),
                        ]
                    )
                    """,
                    at: "Package.swift"
                )
                #expect(findings.map(\.location.line) == [4, 5])
                #expect(findings.last?.message.contains("`NL Census Site` links `NL Census Test Support`") == true)
            }

            @Test
            func `every package of the nio and hummingbird families is heavy`() {
                let findings = Lint.Rule.`heavy dependency`.findings(
                    """
                    let package = Package(
                        name: "census",
                        targets: [
                            .target(name: "Census Mail", dependencies: [.product(name: "NIOIMAP", package: "swift-nio-imap")]),
                            .target(name: "Census Socket", dependencies: [.product(name: "HummingbirdWSClient", package: "hummingbird-websocket-client")]),
                        ]
                    )
                    """,
                    at: "Package.swift"
                )
                #expect(findings.count == 2)
            }
        }
    }
#endif
