#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `sql edge`: Self {
            let statement =
                "A function returns its statement; the statement is run, by its name, only where "
                + "the connection is opened or in the answer of a SQL interface."
            let reason = "A statement can still be narrowed, joined and followed by its caller; rows that were fetched cannot."
            return Self(
                "sql edge",
                statement: statement,
                reason: reason,
                basis: .judgement(nil),
                fix: "return the statement, and run it where the connection is opened: `database.read { db in try "
                    + "statement.fetch.all(db) }`, the `answer(_:_:in:)` of a SQL.Reading or SQL.Writing, the `fetch(_:)` of a "
                    + "FetchKeyRequest or the `run(_:)` of a Transaction.",
                cases: [
                    .init(
                        "outside the connection",
                        "`‹call›` runs inside `‹declaration›`, which does not open the connection. \(statement) \(reason) Fix: make "
                            + "`‹declaration›` return the statement, and run it where the connection is opened (`database.read { db in try "
                            + "statement.fetch.all(db) }`), in the `answer(_:_:in:)` of a SQL.Reading or SQL.Writing, in a "
                            + "FetchKeyRequest's `fetch(_:)` or in a Transaction's `run(_:)`."
                    ),
                    .init(
                        "built here",
                        "`‹call›` runs a statement built here. \(statement) \(reason) Fix: name the statement as a static or function "
                            + "in the `… SQL` target, which cannot run it, and run that here."
                    ),
                ],
                applies: .all([.sql, .not(.any([.tests, .directory("Hosts"), .target(ending: " Schema")]))]),
                check: .detector(
                    sees: "a `fetch.all`, `.one`, `.count` or `.page`, or a `fetchAll`, `fetchOne`, `fetchCount`, "
                        + "`fetchSet`, `fetchCursor` or one-argument `execute`, on a type or with `db`, `database` or "
                        + "`connection`, that is not inside a closure of `read`, `write`, `writeWithoutTransaction`, "
                        + "`withRollback` or `observe`, nor in such an `answer(_:_:in:)`, `fetch(_:)` or `run(_:)`; and one inside that builds "
                        + "its statement there. An executable target is not read",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "fetch inside a query function",
                        at: "Sources/Controls SQLite/Letter.swift",
                        """
                        import SQLite
                        extension Letter {
                          static func pending(_ db: SQLite.Connection) throws -> [Letter] {
                            try Letter.where(\\.isPending).fetchAll(db)
                          }
                        }
                        """
                    ),
                    .breach(
                        "fetch view inside a query function",
                        at: "Sources/Controls SQLite/LetterFetch.swift",
                        """
                        import SQLite
                        extension Letter {
                          static func pending(_ db: SQLite.Connection) throws -> [Letter] {
                            try Letter.where(\\.isPending).fetch.all(db)
                          }
                        }
                        """
                    ),
                    .passes(
                        "page of a named statement inside a read closure",
                        at: "Sources/Controls Store/Letters.swift",
                        """
                        import SQL
                        func newest(_ database: some ISO.`9075`.Database, limit: Cardinal) async throws -> SQL.Page<Letter> {
                          try await database.read { connection in try Letter.newest.fetch.page(connection, limit: limit) }
                        }
                        """
                    ),
                    .breach(
                        "page built at the edge",
                        at: "Sources/Controls Store/LettersBuilt.swift",
                        """
                        import SQL
                        func newest(_ database: some ISO.`9075`.Database, limit: Cardinal) async throws -> SQL.Page<Letter> {
                          try await database.read { connection in try Letter.all.order { $0.id.desc() }.fetch.page(connection, limit: limit) }
                        }
                        """
                    ),
                    .passes(
                        "answer of a SQL interface",
                        at: "Sources/Controls Store/Letters.Newest+SQL.Reading.swift",
                        """
                        import SQL
                        extension Letters.Newest: SQL.Reading {
                          static func answer(_ asked: Input, _ connection: borrowing some SQL.Connection, in _: Void) throws -> SQL.Page<Letter> {
                            try Letter.newest.fetch.page(connection, limit: asked.limit)
                          }
                        }
                        """
                    ),
                    .breach(
                        "bare filename",
                        at: "Letter.swift",
                        """
                        import SQLite
                        func pending(_ db: SQLite.Connection) throws -> [Letter] { try Letter.pending.fetchAll(db) }
                        """
                    ),
                    .passes(
                        "execute that runs no statement",
                        at: "Sources/Controls SQLite/Run.swift",
                        """
                        import SQLite
                        func run(_ db: SQLite.Connection) { process.execute(); executor.execute(job) }
                        """
                    ),
                    .passes(
                        "HTTP client execute in a file that imports a SQL module",
                        at: "Sources/Controls Network/Fetch.swift",
                        """
                        import AsyncHTTPClient
                        import SQLite
                        func send(_ request: Request) async throws { _ = try await HTTPClient.shared.execute(request, timeout: .seconds(1)) }
                        """
                    ),
                    .outside(
                        "execute in a file that imports no SQL module",
                        at: "Sources/Controls Network/Send.swift",
                        """
                        import AsyncHTTPClient
                        func send(_ request: Request) async throws { _ = try await Transport.client.execute(request, deadline: .now()) }
                        """
                    ),
                    .passes(
                        "fetch inside a read closure",
                        at: "Sources/Controls SQLite/Library.swift",
                        """
                        import SQLite
                        extension Library {
                          static func sqlite(_ database: SQLite.Database) -> Self {
                            Self { try await database.read { db in try Letter.pending.fetchAll(db) } }
                          }
                        }
                        """
                    ),
                    .outside(
                        "migration target",
                        at: "Sources/Controls Schema/V1.swift",
                        """
                        let v1 = Version { connection in try Schema.v1.execute(connection) }
                        """
                    ),
                ]
            )
        }
    }
#endif
