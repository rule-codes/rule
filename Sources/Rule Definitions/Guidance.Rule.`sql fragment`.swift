public import Lint_Place

extension Guidance.Rule<Lint.Place> {
    public static var `sql fragment`: Self {
        Self(
            "sql fragment",
            statement: "A `#sql` holds only the fragment that the query builders cannot express, and interpolates its "
                + "columns, tables and values.",
            reason: "The schema checks what is interpolated, never the text around it.",
            basis: .judgement(nil),
            fix: "use the query builders, or interpolate the columns that the fragment reads.",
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
