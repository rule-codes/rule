#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `product edge`: Self {
            Self(
                "product edge",
                statement: "Another product takes only its contract target and its `API` target, as a client, and its Test Support only in a "
                    + "test target; a host repository mounts its `Store` and `Site`.",
                reason: nil,
                basis: .judgement("R13"),
                fix: "go through its client contracts, or move what both need into a library of its own.",
                cases: [
                    .init(
                        "another product's target",
                        "`‹target›` uses `‹dependency›`, another product's ‹role›. Another product takes only its contract target "
                            + "`‹primary›` and its `‹primary› API`, as a client, and its Test Support only in a test target; a host "
                            + "repository mounts its `Store` and `Site`. Fix: go through its client contracts, or move what both need into a "
                            + "library of its own."
                    )
                ],
                applies: .packageFile,
                check: .detector(
                    sees: "the products of other packages that the targets of a manifest depend on; hosts, libraries, the package's own "
                        + "root and test targets are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "another product's store, features and fixtures",
                        at: "Package.swift",
                        count: 3,
                        #"""
                        let package = Package(name: "orchard", dependencies: [.package(url: "https://github.com/acme/dossier.git", branch: \#
                        "main")], targets: [
                            .target(name: "Orchard", dependencies: [
                                .product(name: "Dossier Store", package: "dossier"), .product(name: "Dossier Test Support", package: "dossier"),
                            ]),
                            .target(name: "Orchard Feature", dependencies: [.product(name: "Dossier Feature", package: "dossier")]),
                        ])
                        """#
                    ),
                    .breach(
                        "another product's words, view and adapter",
                        at: "Package.swift",
                        count: 3,
                        #"""
                        let package = Package(name: "orchard", dependencies: [.package(url: "https://github.com/acme/dossier.git", branch: \#
                        "main")], targets: [
                            .target(name: "Orchard", dependencies: [
                                .product(name: "Dossier Words", package: "dossier"), .product(name: "Dossier View", package: "dossier"),
                                .product(name: "Dossier Mail", package: "dossier"),
                            ]),
                        ])
                        """#
                    ),
                    .breach(
                        "another product's remote",
                        at: "Package.swift",
                        #"""
                        let package = Package(name: "orchard", dependencies: [.package(url: "https://github.com/acme/dossier.git", branch: \#
                        "main")], targets: [
                            .target(name: "Orchard", dependencies: [.product(name: "Dossier Remote", package: "dossier")]),
                        ])
                        """#
                    ),
                    .passes(
                        "another product's contract and api, its fixtures in tests, a rule.codes library and the leaf's root",
                        at: "Package.swift",
                        #"""
                        let package = Package(name: "orchard-server", dependencies: [
                            .package(url: "https://github.com/acme/dossier.git", branch: "main"),
                            .package(name: "orchard", path: ".."),
                        ], targets: [
                            .target(name: "Orchard Server", dependencies: [
                                .product(name: "Dossier", package: "dossier"), .product(name: "Dossier API", package: "dossier"),
                                .product(name: "Orchard Store", package: "orchard"), .product(name: "SQL Test Support", package: "swift-sql"),
                            ]),
                            .testTarget(name: "Orchard Server Tests", dependencies: [.product(name: "Dossier Test Support", package: \#
                        "dossier")]),
                        ])
                        """#
                    ),
                    .passes(
                        "a vendor's interface is a library",
                        at: "Package.swift",
                        #"""
                        let package = Package(name: "orchard", dependencies: [
                            .package(url: "https://github.com/rule-interfaces/upstash-qstash", branch: "main"),
                            .package(url: "https://github.com/rule-interfaces/wordpress", branch: "main"),
                        ], targets: [
                            .target(name: "Orchard QStash", dependencies: [
                                .product(name: "Upstash QStash", package: "upstash-qstash"),
                                .product(name: "WordPress HTTP Client", package: "wordpress"),
                            ]),
                        ])
                        """#
                    ),
                    .passes(
                        "an instance uses its product's store, and a host composes stores",
                        at: "Package.swift",
                        #"""
                        let package = Package(name: "nl.acme.books", dependencies: [.package(url: "https://github.com/acme/acme.books.git", \#
                        branch: "main")], targets: [
                            .target(name: "NL Acme Books Fixture", dependencies: [.product(name: "Acme Books Store", package: "acme.books")]),
                        ])
                        """#
                    ),
                    .passes(
                        "a host repository composes stores",
                        at: "Package.swift",
                        #"""
                        let package = Package(name: "acme-books-host", dependencies: [.package(url: \#
                        "https://github.com/rule-codes/identity", branch: "main")], targets: [
                            .target(name: "Acme Books Host", dependencies: [.product(name: "Identity Store", package: "identity")]),
                        ])
                        """#
                    ),
                ]
            )
        }
    }
#endif
