#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `sql seam`: Self {
            Self(
                "sql seam",
                statement: "A SQL target holds rows and builders and executes nothing.",
                reason: nil,
                basis: .judgement(nil),
                fix: "import `SQLite_SQL` for SQLite's dialect (FTS5, JSON, dates, pragmas), which runs nothing, and move what executes "
                    + "a statement into the package's Store target.",
                applies: .packageFile,
                check: .detector(
                    sees: "the imports of `SQLite`, `GRDB` and `ISO_9075_Call_Level_Interface` in the files of each target of a manifest "
                        + "whose name ends in ` SQL`",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "the engine in a SQL target",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: ["Sources/Burrow SQL/Burrow.Item.Text.swift": "public import SQLite"])
                        ),
                        #"let package = Package(name: "burrow", targets: [.target(name: "Burrow SQL")])"#
                    ),
                    .passes(
                        "SQLite's dialect in a SQL target",
                        at: Lint.Place(
                            "Package.swift",
                            beside: Lint.Place.Surroundings(files: [
                                "Sources/Almanac SQL/Search.Text.swift": "public import SQL\nimport SQL_Macros\npublic import SQLite_SQL"
                            ])
                        ),
                        #"let package = Package(name: "Almanac", targets: [.target(name: "Almanac SQL")])"#
                    ),
                    .outside(
                        "outside the manifest",
                        at: "Sources/Burrow SQL/Burrow.Item.Text.swift",
                        "import SQLite"
                    ),
                ]
            )
        }
    }
#endif
