#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `schema migration`: Self {
            let statement = "A migration is written with `#sql`, and a column added with `NOT NULL` says what the table's rows take."
            let reason = "A string is not checked, and rows that exist already have no value for a new column."
            return Self(
                "schema migration",
                statement: statement,
                reason: reason,
                basis: .judgement("Q3"),
                fix: "write `#sql(…)`, and `ON CONFLICT REPLACE DEFAULT …` for such a column.",
                cases: [
                    .init("string", "This runs a string. \(statement) \(reason) Fix: write it as `#sql(…)`."),
                    .init(
                        "not null column",
                        "This adds a `NOT NULL` column and gives the rows that exist no value. \(statement) \(reason) Fix: add `ON "
                            + "CONFLICT REPLACE DEFAULT …`."
                    ),
                ],
                applies: .all([.target(ending: " Schema"), .not(.tests)]),
                check: .detector(
                    sees: "a string given to `execute`, and an `ADD COLUMN` with `NOT NULL` and no `ON CONFLICT REPLACE "
                        + "DEFAULT`, in a migration that is not locked yet",
                    repair: .expensive(why: "a migration that has run is not changed any more")
                ),
                examples: [
                    .breach(
                        "string and bare not null",
                        at: "Sources/Census Schema/V2.swift",
                        count: 2,
                        """
                        import SQLite
                        let v2 = Version { db in
                          try db.execute(sql: "CREATE TABLE notes (id INTEGER PRIMARY KEY)")
                          try #sql("ALTER TABLE notes ADD COLUMN title TEXT NOT NULL").execute(db)
                        }
                        """
                    ),
                    .passes(
                        "sql with a default",
                        at: "Sources/Census Schema/V2.swift",
                        """
                        import SQLite
                        let v2 = Version { db in
                          try #sql("ALTER TABLE notes ADD COLUMN title TEXT NOT NULL ON CONFLICT REPLACE DEFAULT ''").execute(db)
                        }
                        """
                    ),
                    .outside("outside a schema target", at: "Sources/Census/Notes.swift", "let text = \"ALTER TABLE notes ADD COLUMN title TEXT NOT NULL\""),
                ]
            )
        }
    }
#endif
