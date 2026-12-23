#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `sql label`: Self {
            Self(
                "sql label",
                statement: "A statement is typed: no `sql:` argument hands raw SQL text to an executor.",
                reason: "Text passes by the typed statements and the schema, so nothing checks it before it runs.",
                basis: .judgement(nil),
                fix: "write the statement with `@Table` query builders and `@Selection` rows, and execute that; a fragment "
                    + "they cannot express yet becomes a `#sql`, which `sql fragment` and `sql registry` judge.",
                applies: .not(.tests),
                check: .detector(
                    sees: "every call argument labelled `sql:`",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "argument",
                        at: "Controls/SQLLabel.swift",
                        """
                        func count() throws -> Int? {
                          try Int.fetchOne(db, sql: "SELECT count(*) FROM item")
                        }
                        """
                    ),
                    .passes(
                        "parameter declaration",
                        at: "Controls/SQLLabelDeclaration.swift",
                        """
                        func execute(sql: Statement) {}
                        """
                    ),
                ]
            )
        }
    }
#endif
