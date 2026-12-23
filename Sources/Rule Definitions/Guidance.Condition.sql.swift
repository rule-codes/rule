#if Command
    public import Lint_Place

    extension Guidance.Condition<Lint.Place> {
        public static var sql: Self {
            .imports("a SQL module") { module in
                ["SQL_", "SQLite", "PostgreSQL", "ISO_9075", "StructuredQueries"].contains { module.hasPrefix($0) }
                    || module == "SQL" || module.hasSuffix("_SQL") || module.hasSuffix("_SQLite")
            }
        }
    }
#endif
