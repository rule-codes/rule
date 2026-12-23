#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `store by hand`: Self {
            Self(
                "store by hand",
                statement: "A store answers its contract as a SQL interface, each operation in a file of its own, and not in "
                    + "closures of an initializer that each open the database.",
                reason: "A closure for every operation repeats how the database is opened.",
                basis: .link("https://github.com/rule-codes/issues/issues/280"),
                fix: "declare `extension <Contract>: SQL.Interface`, keep the initializer as `self.init(over: database)` "
                    + "(`SQL.Awaited(database)` where the database may not be there yet), and answer each operation in "
                    + "`<Contract>.<Operation>+SQL.Reading.swift` or `+SQL.Writing.swift`.",
                applies: .all([.sql, .not(.any([.tests, .directory("Hosts"), .target(ending: " Schema")]))]),
                check: .detector(
                    sees: "an initializer with a parameter of a `Database` type that calls `self.init` or `Self` with "
                        + "closures, each of which runs one `read` or `write` on that database and awaits nothing else. An "
                        + "operation that does more, such as a second transaction or a call after the write, keeps its "
                        + "contract out",
                    repair: .expensive(why: "the repair moves each operation into a file of its own and needs a test per answer")
                ),
                examples: [
                    .breach(
                        "closure for each operation",
                        at: "Sources/Controls Store/Letters.swift",
                        """
                        import SQL
                        extension Letters {
                          public init<Database: ISO.`9075`.Database>(_ database: @escaping @Sendable () async -> Database?) {
                            self.init(
                              count: { _ in
                                guard let database = await database() else { throw .unavailable }
                                return try await database.read { connection in try Letter.counted.fetch.one(connection) }
                              },
                              keep: { input in
                                guard let database = await database() else { throw .unavailable }
                                try await database.write { connection in try Letter.keeping(input).execute(connection) }
                              }
                            )
                          }
                        }
                        """
                    ),
                    .breach(
                        "database that is there",
                        at: "Sources/Controls Store/LettersDirect.swift",
                        """
                        import SQLite
                        extension Letters {
                          init(database: SQLite.Database) {
                            self.init(all: { _ in try await database.read { db in try Letter.all.fetch.all(db) }.compactMap(Letter.init) })
                          }
                        }
                        """
                    ),
                    .passes(
                        "SQL interface",
                        at: "Sources/Controls Store/Letters+SQL.Interface.swift",
                        """
                        import SQL
                        extension Letters: SQL.Interface {
                          public init<Database: ISO.`9075`.Database>(_ database: @escaping @Sendable () async -> Database?) {
                            self.init(over: SQL.Awaited(database))
                          }
                        }
                        """
                    ),
                    .passes(
                        "operation that tells others after the write",
                        at: "Sources/Controls Store/Issues.swift",
                        """
                        import SQL
                        extension Issues {
                          init(database: SQLite.Database, notify: @escaping @Sendable () async -> Void) {
                            self.init(
                              count: { _ in try await database.read { db in try Issue.counted.fetch.one(db) } },
                              keep: { input in
                                try await database.write { db in try Issue.keeping(input).execute(db) }
                                await notify()
                              }
                            )
                          }
                        }
                        """
                    ),
                    .passes(
                        "operation with two transactions",
                        at: "Sources/Controls Store/Queue.swift",
                        """
                        import SQL
                        extension Queue {
                          init(database: SQLite.Database) {
                            self.init(take: { input in
                              let next = try await database.read { db in try Job.next.fetch.one(db) }
                              try await database.write { db in try Job.taking(next).execute(db) }
                            })
                          }
                        }
                        """
                    ),
                    .outside(
                        "test target",
                        at: "Tests/Controls Tests/Letters.swift",
                        """
                        import SQL
                        extension Letters {
                          init(database: SQLite.Database) {
                            self.init(count: { _ in try await database.read { db in try Letter.counted.fetch.one(db) } })
                          }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
