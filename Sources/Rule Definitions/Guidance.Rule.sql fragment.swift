#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `sql fragment`: Self {
            let statement =
                "A `#sql` holds only the fragment that the query builders cannot express, and interpolates its "
                + "columns, tables and values."
            let reason = "The schema checks what is interpolated, never the text around it."
            return Self(
                "sql fragment",
                statement: statement,
                reason: reason,
                basis: .judgement(nil),
                fix: "use the query builders, or interpolate the columns that the fragment reads.",
                cases: [
                    .init(
                        "statement",
                        "This `#sql` is a whole statement. \(statement) \(reason) Fix: build it with `@Table` and `@Selection`, `With` "
                            + "for a common table expression, or move schema into the `… Schema` target."
                    ),
                    .init(
                        "quoted",
                        "This `#sql` names a table or column by a quoted identifier. \(statement) \(reason) Fix: interpolate the column "
                            + "(`\\(Table.columns.name)`) or the table (`\\(Table.self)`)."
                    ),
                    .init(
                        "literal",
                        "This `#sql` interpolates nothing, so it is text the builders could state. \(statement) \(reason) Fix: use the "
                            + "builders (`true`, a column, an operator) or interpolate the columns it reads."
                    ),
                ],
                applies: .not(.any([.tests, .target(ending: " Schema")])),
                check: .detector(
                    sees: "a `#sql` that is a whole statement, names a table or column by a quoted identifier, or "
                        + "interpolates nothing; not whether the builders really cannot express it",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "whole statement",
                        at: "Sources/Controls SQLite/Latest.swift",
                        """
                        let latest = #sql("SELECT max(\\(Update.columns.day)) FROM \\(Update.self)", as: String?.self)
                        """
                    ),
                    .breach(
                        "quoted identifier",
                        at: "Sources/Controls SQLite/Flagged.swift",
                        """
                        let flagged = #sql(#""listed"."flagged""#, as: Bool.self)
                        """
                    ),
                    .passes(
                        "interpolated columns",
                        at: "Sources/Controls SQLite/Matches.swift",
                        """
                        let matches = #sql("harvest_matches(\\(Listed.columns.text), \\(search))", as: Bool.self)
                        """
                    ),
                    .outside(
                        "schema target",
                        at: "Sources/Controls Schema/V1.swift",
                        """
                        let v1 = #sql("CREATE TABLE item (id INTEGER PRIMARY KEY)")
                        """
                    ),
                ]
            )
        }
    }
#endif
