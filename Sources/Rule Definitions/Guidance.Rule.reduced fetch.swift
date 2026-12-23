#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `reduced fetch`: Self {
            Self(
                "reduced fetch",
                statement: "The database filters, sorts, groups, counts, searches and cuts; Swift does not do so with the rows "
                    + "of a `fetch.all`.",
                reason: "The work and the memory then grow with every stored row, and a limit on the read does not change that.",
                basis: .judgement(nil),
                fix: "ask the database for the answer: a `where`, an `order` with a `limit`, `newest(per:by:)`, "
                    + "`fetch.count`, `fetch.one`, or a select of the columns used.",
                applies: .not(.tests),
                check: .detector(
                    sees: "such work in the chain of a `fetch.all`, in a `for … where`, or through the `let` the rows were "
                        + "read into; a call to a function of the same module that returns the rows of a `fetch.all` counts "
                        + "as one. Rows grouped by a key path and read only as `groups[parent.id]` put children under their "
                        + "parents and are no finding",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "filtered in the chain",
                        at: "Sources/Controls Store/Open.swift",
                        """
                        func open(_ db: borrowing SQLite.Connection) throws -> [Item] {
                          try Item.order(by: \\.id).limit(50).fetch.all(db).filter { $0.isOpen }
                        }
                        """
                    ),
                    .breach(
                        "searched after a binding",
                        at: "Sources/Controls Store/Newest.swift",
                        """
                        func newest(_ db: borrowing SQLite.Connection) throws -> Item? {
                          let items = try Item.fetch.all(db)
                          return items.map(Item.init).max { $0.at < $1.at }
                        }
                        """
                    ),
                    .breach(
                        "in a for where",
                        at: "Sources/Controls Store/Loop.swift",
                        """
                        func open(_ db: borrowing SQLite.Connection) throws {
                          for item in try Item.fetch.all(db) where item.isOpen { print(item) }
                        }
                        """
                    ),
                    .passes(
                        "used whole",
                        at: "Sources/Controls Store/Items.swift",
                        """
                        func items(_ db: borrowing SQLite.Connection) throws -> [Row] {
                          let items = try Item.where { $0.isOpen }.limit(50).fetch.all(db)
                          return items.map(Row.init)
                        }
                        """
                    ),
                    .breach(
                        "through a helper",
                        at: "Sources/Controls Store/Open.swift",
                        """
                        func all(_ db: borrowing SQLite.Connection) throws -> [Item] {
                          try Item.fetch.all(db, maximum: 500)
                        }
                        func open(_ db: borrowing SQLite.Connection) throws -> [Item] {
                          try all(db).filter { $0.isOpen }
                        }
                        """
                    ),
                    .breach(
                        "through a helper and a binding",
                        at: "Sources/Controls Store/Newest.swift",
                        """
                        func all(_ db: borrowing SQLite.Connection) throws -> [Item] {
                          return try Item.fetch.all(db, maximum: 500).map { $0 }
                        }
                        func newest(_ db: borrowing SQLite.Connection) throws -> Item? {
                          let items = try all(db)
                          return items.max { $0.at < $1.at }
                        }
                        """
                    ),
                    .passes(
                        "helper used whole",
                        at: "Sources/Controls Store/Items.swift",
                        """
                        func all(_ db: borrowing SQLite.Connection) throws -> [Item] {
                          try Item.fetch.all(db, maximum: 500)
                        }
                        func items(_ db: borrowing SQLite.Connection) throws -> [Row] {
                          try all(db).map(Row.init)
                        }
                        """
                    ),
                    .outside(
                        "in a test file",
                        at: "Tests/Controls Store Tests/Items Tests.swift",
                        """
                        let open = try Item.fetch.all(db).filter { $0.isOpen }
                        """
                    ),
                    .missed(
                        "in an if inside the loop",
                        at: "Sources/Controls Store/Loop.swift",
                        why: "an `if` in the body of a loop is not read",
                        """
                        func open(_ db: borrowing SQLite.Connection) throws {
                          for item in try Item.fetch.all(db) { if item.isOpen { print(item) } }
                        }
                        """
                    ),
                    .missed(
                        "through a struct",
                        at: "Sources/Controls Store/Answer.swift",
                        why: "rows kept in a property are not followed",
                        """
                        func open(_ db: borrowing SQLite.Connection) throws -> [Item] {
                          let answer = Answer(items: try Item.fetch.all(db))
                          return answer.items.filter { $0.isOpen }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
