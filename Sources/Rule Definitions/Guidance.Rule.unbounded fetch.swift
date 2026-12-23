#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unbounded fetch`: Self {
            Self(
                "unbounded fetch",
                statement: "A `fetch.all` has a bound: a `.limit(` in its chain, or a stated `maximum:`.",
                reason: "Without one it loads every matching row into memory, and the number of rows can grow without end.",
                basis: .judgement(nil),
                fix: "bound the statement in the same chain, `statement.limit(n).fetch.all(connection)`; state the bound "
                    + "of a read that is small by nature, `fetch.all(connection, maximum: n)`, which throws when the "
                    + "database returns more; or page through it.",
                applies: .not(.tests),
                check: .detector(
                    sees: "every `fetch.all` with neither in the same chain, except of rows that a write returns",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "without a limit",
                        at: "Sources/Controls Store/Items.swift",
                        """
                        func items(_ db: borrowing SQLite.Connection) throws -> [Item] {
                          try Item.order(by: \\.id).fetch.all(db)
                        }
                        """
                    ),
                    .passes(
                        "after a limit",
                        at: "Sources/Controls Store/Page.swift",
                        """
                        func items(_ db: borrowing SQLite.Connection) throws -> [Item] {
                          try Item.order(by: \\.id).limit(50).fetch.all(db)
                        }
                        """
                    ),
                    .passes(
                        "with a stated maximum",
                        at: "Sources/Controls Store/Kinds.swift",
                        """
                        func kinds(_ db: borrowing SQLite.Connection) throws -> [Kind] {
                          try Kind.order(by: \\.id).fetch.all(db, maximum: 16)
                        }
                        """
                    ),
                    .outside(
                        "in a test file",
                        at: "Tests/Controls Store Tests/Items Tests.swift",
                        """
                        let items = try Item.fetch.all(db)
                        """
                    ),
                ]
            )
        }
    }
#endif
