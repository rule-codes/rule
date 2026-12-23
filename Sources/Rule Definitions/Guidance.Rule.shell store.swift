#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `shell store`: Self {
            Self(
                "shell store",
                statement: "an app, a command line, an MCP server and the server are shells over the product root: each calls the "
                    + "client contracts or the use cases, and never imports a `Store` target.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "store dependency",
                        "an app, a command line, an MCP server and the server are shells over the product root: each calls the client "
                            + "contracts or the use cases, and never imports a `Store` target. `‹target›` depends on `‹dependency›`; call a "
                            + "client contract or a use case instead, and let the use case hold the store. An app or server leaf that opens "
                            + "the database over its driver may build the store there and hand it on."
                    )
                ],
                applies: .manifestFile,
                check: .detector(
                    sees: "in a manifest, a `Store` dependency of a shell target or of any target of an app, server or command "
                        + "line leaf; `Store` and Test Support targets, and an app or server target that links the database "
                        + "driver, are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "app leaf",
                        at: "census-app/Package.swift",
                        count: 2,
                        #"""
                        let package = Package(name: "census-app", dependencies: [.package(name: "census", path: "..")], targets: [
                            .target(name: "Census App", dependencies: [
                                .product(name: "Census Store", package: "census"), .product(name: "Census", package: "census"),
                            ]),
                            .target(name: "Census SwiftUI", dependencies: [.product(name: "Census Store", package: "census")]),
                            .testTarget(name: "Census App Tests", dependencies: [.product(name: "Census Store", package: "census")]),
                        ])
                        """#
                    ),
                    .breach(
                        "server leaf and command line leaf",
                        at: "census-server/Package.swift",
                        count: 2,
                        #"""
                        let package = Package(name: "census-server", dependencies: [.package(name: "census", path: "..")], targets: [
                            .target(name: "Census Server", dependencies: [.product(name: "Census Store", package: "census")]),
                            .executableTarget(name: "census-server", dependencies: [.product(name: "Board Store", package: "board")]),
                        ])
                        """#
                    ),
                    .breach(
                        "command and mcp in the root",
                        at: "Package.swift",
                        count: 2,
                        #"""
                        let package = Package(name: "census", targets: [
                            .target(name: "Census Command", dependencies: [.target(name: "Census Store")]),
                            .target(name: "Census MCP", dependencies: ["Census Store", "Census"]),
                            .target(name: "Census Store", dependencies: [.target(name: "Census SQL")]),
                            .target(name: "Census Test Support", dependencies: [.target(name: "Census Store")]),
                        ])
                        """#
                    ),
                    .passes(
                        "shells over the contracts",
                        at: "census-cli/Package.swift",
                        #"""
                        let package = Package(name: "census-cli", dependencies: [.package(name: "census", path: "..")], targets: [
                            .target(name: "Census CLI", dependencies: [
                                .product(name: "Census", package: "census"), .product(name: "Census Remote", package: "census"),
                                .product(name: "Census Command", package: "census"),
                            ]),
                            .testTarget(name: "Census CLI Tests", dependencies: [.product(name: "Census Store", package: "census")]),
                        ])
                        """#
                    ),
                    .passes(
                        "the server and app leaves open the store over their driver",
                        at: "census-server/Package.swift",
                        #"""
                        let package = Package(name: "census-server", dependencies: [.package(name: "census", path: "..")], targets: [
                            .target(name: "Census Server", dependencies: [
                                .product(name: "Census Store", package: "census"),
                                .product(name: "PostgreSQL", package: "postgresql"),
                            ]),
                            .executableTarget(name: "census-server", dependencies: [.target(name: "Census Server")]),
                        ])
                        """#
                    ),
                    .breach(
                        "a command line leaf with a driver",
                        at: "census-cli/Package.swift",
                        #"""
                        let package = Package(name: "census-cli", dependencies: [.package(name: "census", path: "..")], targets: [
                            .target(name: "Census CLI", dependencies: [
                                .product(name: "Census Store", package: "census"), .product(name: "SQLite", package: "sqlite"),
                            ]),
                        ])
                        """#
                    ),
                    .passes(
                        "the film leaf and the root's use case",
                        at: "Package.swift",
                        #"""
                        let package = Package(name: "census", targets: [
                            .target(name: "Census Survey", dependencies: [.target(name: "Census Store")]),
                            .target(name: "Census Store", dependencies: [.target(name: "Census SQL")]),
                        ])
                        """#
                    ),
                ]
            )
        }
    }
#endif
