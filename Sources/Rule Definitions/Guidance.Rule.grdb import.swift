#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `grdb import`: Self {
            Self(
                "grdb import",
                statement: "The database is reached through `SQLite` and `SQL`, never through GRDB.",
                reason: "The stack does not run on GRDB: it would be a second driver beside `SQLite`, with connections of its "
                    + "own and without the typed statements.",
                basis: .judgement(nil),
                fix: "use `SQLite.Database`, `SQLite.Connection` and the statements of `SQL`, and add to rule-codes/sqlite "
                    + "what is missing there.",
                applies: .always,
                check: .detector(
                    sees: "every `import GRDB`, of any access level or of a single declaration, and every string in a "
                        + "manifest that names the GRDB.swift package",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "in a domain target",
                        at: "Sources/Controls SQLite/Store.swift",
                        """
                        public import GRDB
                        import SQLite
                        """
                    ),
                    .breach(
                        "manifest dependency",
                        at: "Package.swift",
                        """
                        let package = Package(
                          name: "Controls",
                          dependencies: [.package(url: "https://github.com/groue/GRDB.swift", from: "7.6.0")]
                        )
                        """
                    ),
                    .breach(
                        "versioned manifest dependency",
                        at: "Package@swift-6.0.swift",
                        """
                        let package = Package(dependencies: [.package(url: "https://github.com/groue/GRDB.swift", from: "7.6.0")])
                        """
                    ),
                    .passes(
                        "file named like a manifest",
                        at: "MyPackage.swift",
                        """
                        let package = Package(dependencies: [.package(url: "https://github.com/groue/GRDB.swift", from: "7.6.0")])
                        """
                    ),
                    .passes(
                        "swift-sqlite",
                        at: "Sources/Controls SQLite/Store.swift",
                        """
                        import SQLite
                        import SQL
                        """
                    ),
                ]
            )
        }
    }
#endif
