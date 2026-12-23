#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `shaped returning`: Self {
            Self(
                "shaped returning",
                statement: "The rows of a `returning` are not filtered, cut or grouped in Swift.",
                reason: "That is work for the database. The rows have no defined order, so sorting them in Swift is right.",
                basis: .link("https://sqlite.org/lang_returning.html"),
                fix: "put the condition in the `where` of the statement, if it should change only those rows. Otherwise "
                    + "filter, cut or group with a select in the same transaction, which for a `delete` comes before it. An "
                    + "`order` and a `limit` in the sub-select that the statement reads choose which rows are changed, not "
                    + "the order in which they come back.",
                applies: .not(.tests),
                check: .detector(
                    sees: "such work in the same chain, in a `for … where`, and through the `let` the rows were read into, "
                        + "also where they are sorted first",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "sorted after the statement",
                        at: "Sources/Controls Store/Lease.swift",
                        """
                        func lease(_ db: borrowing SQLite.Connection) throws -> [Item] {
                          let leased = try Item.where { $0.isFree }.update { $0.owner = 1 }.returning { $0 }.fetch.all(db)
                          return leased.sorted { $0.due < $1.due }
                        }
                        """
                    ),
                    .breach(
                        "filtered after the statement",
                        at: "Sources/Controls Store/Lease.swift",
                        """
                        func lease(_ db: borrowing SQLite.Connection) throws -> [Item] {
                          let leased = try Item.where { $0.isFree }.update { $0.owner = 1 }.returning { $0 }.fetch.all(db)
                          return leased.filter { $0.isOpen }
                        }
                        """
                    ),
                    .breach(
                        "filtered in a for where",
                        at: "Sources/Controls Store/Lease.swift",
                        """
                        func lease(_ db: borrowing SQLite.Connection) throws {
                          let leased = try Item.update { $0.owner = 1 }.returning { $0 }.fetch.all(db)
                          for item in leased where item.isOpen { print(item) }
                        }
                        """
                    ),
                    .breach(
                        "cut after the statement",
                        at: "Sources/Controls Store/Lease.swift",
                        """
                        func lease(_ db: borrowing SQLite.Connection) throws -> [Item] {
                          let leased = try Item.where { $0.isFree }.update { $0.owner = 1 }.returning { $0 }.fetch.all(db)
                          return Swift.Array(leased.prefix(3))
                        }
                        """
                    ),
                    .breach(
                        "sorted and then cut",
                        at: "Sources/Controls Store/Lease.swift",
                        """
                        func lease(_ db: borrowing SQLite.Connection) throws -> [Item] {
                          let leased = try Item.where { $0.isFree }.update { $0.owner = 1 }.returning { $0 }.fetch.all(db)
                          let ordered = leased.sorted { $0.due < $1.due }
                          return Swift.Array(ordered.prefix(3))
                        }
                        """
                    ),
                    .breach(
                        "grouped by the standard library",
                        at: "Sources/Controls Store/Moved.swift",
                        """
                        func moved(_ db: borrowing SQLite.Connection) throws {
                          let rows = try Item.update { $0.owner = 1 }.returning { $0 }.fetch.all(db)
                          _ = Swift.Dictionary(grouping: rows, by: \\.kind)
                        }
                        """
                    ),
                    .passes(
                        "used whole",
                        at: "Sources/Controls Store/Lease.swift",
                        """
                        func lease(_ db: borrowing SQLite.Connection) throws -> [Row] {
                          let leased = try Item.update { $0.owner = 1 }.returning { $0 }.fetch.all(db)
                          return leased.map(Row.init)
                        }
                        """
                    ),
                    .outside(
                        "in a test file",
                        at: "Tests/Controls Store Tests/Lease Tests.swift",
                        """
                        let rows = try Item.update { $0.owner = 1 }.returning { $0 }.fetch.all(db).sorted { $0.due < $1.due }
                        """
                    ),
                ]
            )
        }
    }
#endif
