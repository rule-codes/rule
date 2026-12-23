#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `shell store Tests` {
            @Test
            func `each shell target that depends on a store is flagged, and its tests are not`() {
                let findings = Lint.Rule.`shell store`.findings(
                    """
                    let package = Package(name: "census-cli", dependencies: [.package(name: "census", path: "..")], targets: [
                        .target(name: "Census CLI", dependencies: [
                            .product(name: "Census", package: "census"),
                            .product(name: "Census Store", package: "census"),
                        ]),
                        .testTarget(name: "Census CLI Tests", dependencies: [.product(name: "Census Store", package: "census")]),
                    ])
                    """,
                    at: "census-cli/Package.swift"
                )
                #expect(findings.map(\.location.line) == [4])
                #expect(findings.first?.message.contains("`Census CLI` depends on `Census Store`") == true)
            }

            @Test
            func `the root's command and mcp are shells, and its use case and test support are not`() {
                let findings = Lint.Rule.`shell store`.findings(
                    """
                    let package = Package(name: "census", targets: [
                        .target(name: "Census MCP", dependencies: ["Census Store"]),
                        .target(name: "Census Survey", dependencies: ["Census Store"]),
                        .target(name: "Census Test Support", dependencies: ["Census Store"]),
                    ])
                    """,
                    at: "Package.swift"
                )
                #expect(findings.map(\.location.line) == [2])
            }

            @Test
            func `a film leaf is no shell`() {
                let findings = Lint.Rule.`shell store`.findings(
                    """
                    let package = Package(name: "census-film", dependencies: [.package(name: "census", path: "..")], targets: [
                        .target(name: "Census Film", dependencies: [.product(name: "Census Store", package: "census")]),
                    ])
                    """,
                    at: "census-film/Package.swift"
                )
                #expect(findings.isEmpty)
            }
            @Test
            func `a server or app leaf that opens the database over its driver composes the store`() {
                let server = Lint.Rule.`shell store`.findings(
                    """
                    let package = Package(name: "guestbook-server", dependencies: [.package(name: "guestbook", path: "..")], targets: [
                        .target(name: "Guestbook Server", dependencies: [
                            .product(name: "Guestbook Store", package: "guestbook"),
                            .product(name: "PostgreSQL", package: "postgresql"),
                        ]),
                        .executableTarget(name: "guestbook-server", dependencies: [.target(name: "Guestbook Server")]),
                    ])
                    """,
                    at: "guestbook-server/Package.swift"
                )
                let app = Lint.Rule.`shell store`.findings(
                    """
                    let package = Package(name: "guestbook-app", dependencies: [.package(name: "guestbook", path: "..")], targets: [
                        .target(name: "Guestbook App", dependencies: [
                            .product(name: "Guestbook Store", package: "guestbook"),
                            .product(name: "SQLite", package: "sqlite"),
                        ]),
                        .target(name: "Guestbook SwiftUI", dependencies: [.product(name: "Guestbook Store", package: "guestbook")]),
                    ])
                    """,
                    at: "guestbook-app/Package.swift"
                )
                #expect(server.isEmpty)
                #expect(app.map(\.location.line) == [6])
            }

            @Test
            func `a command line leaf or a root shell with a driver still calls the store`() {
                let cli = Lint.Rule.`shell store`.findings(
                    """
                    let package = Package(name: "census-cli", dependencies: [.package(name: "census", path: "..")], targets: [
                        .target(name: "Census CLI", dependencies: [
                            .product(name: "Census Store", package: "census"), .product(name: "SQLite", package: "sqlite"),
                        ]),
                    ])
                    """,
                    at: "census-cli/Package.swift"
                )
                let root = Lint.Rule.`shell store`.findings(
                    """
                    let package = Package(name: "census", targets: [
                        .target(name: "Census Server", dependencies: ["Census Store", .product(name: "PostgreSQL", package: "postgresql")]),
                    ])
                    """,
                    at: "Package.swift"
                )
                #expect(cli.map(\.location.line) == [3])
                #expect(root.map(\.location.line) == [2])
            }
        }
    }
#endif
