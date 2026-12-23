#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `sql string`: Self {
            Self(
                "sql string",
                statement: "SQL is not written in a String.",
                reason: "Nothing checks a String against the schema.",
                basis: .judgement(nil),
                fix: "build the statement with the query builders. A literal given directly to `#sql` is judged by `sql "
                    + "registry` instead.",
                applies: .not(.tests),
                check: .detector(
                    sees: "a string literal whose text begins with an upper-case SQL statement in its clause shape: SELECT "
                        + "… FROM, INSERT [OR …] INTO, REPLACE INTO, UPDATE … SET, DELETE FROM, CREATE, ALTER or DROP of a "
                        + "table, index, trigger or view, PRAGMA name, WITH … SELECT, BEGIN TRANSACTION; not a bare "
                        + "keyword, prose or lower-case SQL",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "statement",
                        at: "Controls/SQLString.swift",
                        """
                        let statement = "SELECT name FROM holder"
                        """
                    ),
                    .passes(
                        "macro argument",
                        at: "Controls/SQLStringMacro.swift",
                        """
                        let fragment = #sql("SELECT 1")
                        let title = "Select Documents"
                        """
                    ),
                ]
            )
        }
    }
#endif
