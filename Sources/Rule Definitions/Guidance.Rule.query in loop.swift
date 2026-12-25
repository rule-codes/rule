#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `query in loop`: Self {
            Self(
                "query in loop",
                statement: "One statement answers for all rows of a loop; a loop does not send one in each pass.",
                reason: "The number of statements grows with the rows the loop runs over.",
                basis: .judgement(nil),
                fix: "write one statement for all of them: a `where … in`, a join, a `group`, or `newest(per:by:)`.",
                applies: .not(.any([.tests, .path(containing: "Migration"), .target(ending: " Test Support"), .target(ending: " Schema")])),
                check: .detector(
                    sees: "a statement in the body of a `for`, `while` or `repeat`, or in the closure of a `map`, "
                        + "`compactMap`, `flatMap` or `forEach`; a call to a function of the same module that sends one is "
                        + "read too. A `forEach(maximum:)`, which walks in runs, and a loop that executes each statement of "
                        + "a list are not read",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "for body",
                        at: "Sources/Controls Store/Runs.swift",
                        """
                        func runs(_ db: borrowing SQLite.Connection, _ sweeps: [Sweep]) throws -> [[Result]] {
                          var all: [[Result]] = []
                          for sweep in sweeps { all.append(try Result.where { $0.sweep.eq(sweep.id) }.fetch.all(db)) }
                          return all
                        }
                        """
                    ),
                    .breach(
                        "map closure",
                        at: "Sources/Controls Store/Heads.swift",
                        """
                        func heads(_ db: borrowing SQLite.Connection, _ names: [String]) throws -> [Head?] {
                          try names.map { name in try Head.where { $0.name.eq(name) }.fetch.one(db) }
                        }
                        """
                    ),
                    .passes(
                        "sequence of a for",
                        at: "Sources/Controls Store/Print.swift",
                        """
                        func show(_ db: borrowing SQLite.Connection) throws {
                          for item in try Item.limit(10).fetch.all(db) { print(item) }
                        }
                        """
                    ),
                    .passes(
                        "batch",
                        at: "Sources/Controls Store/Save.swift",
                        """
                        func save(_ db: borrowing SQLite.Connection, _ items: [Item]) throws {
                          try items.forEach(maximum: SQL.Batch.maximum) { chunk in try Item.insert { chunk }.execute(db) }
                        }
                        """
                    ),
                    .outside(
                        "migration",
                        at: "Sources/Controls Store/Controls.Migration.swift",
                        """
                        func migrate(_ db: borrowing SQLite.Connection) throws {
                          for statement in statements { try db.execute(statement) }
                        }
                        """
                    ),
                    .outside(
                        "a schema's backfill",
                        at: "Sources/Controls Schema/Controls.Version2.swift",
                        """
                        func run(_ db: borrowing SQLite.Connection) throws {
                          for id in ids { _ = try Item.where { $0.id.eq(id) }.fetch.one(db) }
                        }
                        """
                    ),
                    .outside(
                        "in a test file",
                        at: "Tests/Controls Store Tests/Items Tests.swift",
                        """
                        for id in ids { _ = try Item.where { $0.id.eq(id) }.fetch.one(db) }
                        """
                    ),
                    .breach(
                        "through a helper",
                        at: "Sources/Controls Store/Runs.swift",
                        """
                        func run(_ db: borrowing SQLite.Connection, _ sweep: Sweep) throws -> [Result] {
                          try Result.where { $0.sweep.eq(sweep.id) }.fetch.all(db, maximum: 100)
                        }
                        func runs(_ db: borrowing SQLite.Connection, _ sweeps: [Sweep]) throws -> [[Result]] {
                          var all: [[Result]] = []
                          for sweep in sweeps { all.append(try run(db, sweep)) }
                          return all
                        }
                        """
                    ),
                    .passes(
                        "helper outside a loop",
                        at: "Sources/Controls Store/Latest.swift",
                        """
                        func run(_ db: borrowing SQLite.Connection, _ sweep: Sweep) throws -> [Result] {
                          try Result.where { $0.sweep.eq(sweep.id) }.fetch.all(db, maximum: 100)
                        }
                        func latest(_ db: borrowing SQLite.Connection, _ sweep: Sweep) throws -> [Result] {
                          try run(db, sweep)
                        }
                        """
                    ),
                    .passes(
                        "helper without a statement",
                        at: "Sources/Controls Store/Labels.swift",
                        """
                        func label(_ sweep: Sweep) -> String { sweep.name }
                        func labels(_ sweeps: [Sweep]) -> [String] {
                          var all: [String] = []
                          for sweep in sweeps { all.append(label(sweep)) }
                          return all
                        }
                        """
                    ),
                    .passes(
                        "list of statements",
                        at: "Sources/Controls Store/Schema.swift",
                        """
                        func install(_ db: borrowing SQLite.Connection) throws {
                          for statement in Schema.statements { _ = try db.execute(statement.query) }
                        }
                        """
                    ),
                    .passes(
                        "over batches",
                        at: "Sources/Controls Store/Keep.swift",
                        """
                        func keep(_ db: borrowing SQLite.Connection, _ records: [Item]) throws {
                          for batch in Store.batches(records) { try Item.keeping(batch).execute(db) }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
