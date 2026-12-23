#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Definitions
    import Testing

    @testable import Rule_Linter_Rule_SQL

    @Suite
    struct `Lint.Rule.SQL.Edge Tests` {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
    }

    extension `Lint.Rule.SQL.Edge Tests` {
        static func findings(
            _ source: Swift::String,
            file: Swift::String = "Sources/Almanac SQLite/Letter+SQLite.swift"
        ) -> [Diagnostic.Record] {
            Lint.Rule.`sql edge`.observe(Lint.Source.parsed(from: "import SQL; " + source, file: Lint.Source.Name(file)), .warning).findings
        }
    }

    extension `Lint.Rule.SQL.Edge Tests`.Unit {
        @Test(arguments: ["fetchAll", "fetchOne", "fetchCount", "fetchSet", "fetchCursor", "execute"])
        func `each execution call in a query function fires`(call: Swift::String) {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings(
                """
                extension Letter {
                  static func pending(_ db: SQLite.Connection) throws {
                    _ = try Letter.where(\\.isPending).\(call)(db)
                  }
                }
                """
            )
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`Letter.pending(_:)`") == true)
        }

        @Test
        func `a stored connection does not make a method an edge`() {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings(
                """
                struct Storage {
                  let database: SQLite.Connection
                  func history() throws -> [Row] { try Row.all.fetchAll(database) }
                }
                """
            )
            #expect(findings.count == 1)
        }

        @Test
        func `read and write closures are edges`() {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings(
                """
                extension Library {
                  static func sqlite(_ database: SQLite.Database) -> Self {
                    Self(
                      list: { try await database.read { db in try Letter.pending.fetchAll(db) } },
                      mark: { id in try await database.write { try Mark.insertion(id).execute($0) } },
                      raw: { try database.writeWithoutTransaction { db in try Letter.deletion.execute(db) } }
                    )
                  }
                }
                """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a fetch key request is an edge`() {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings(
                """
                struct Request: FetchKeyRequest {
                  func fetch(_ db: SQLite.Connection) throws -> [Letter] { try Letter.all.fetchAll(db) }
                }
                extension Other: SQLite.FetchKeyRequest {
                  func fetch(_ db: SQLite.Connection) throws -> Int { try Letter.all.fetchCount(db) }
                }
                """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `message names the declaration and the fix`() {
            let message = `Lint.Rule.SQL.Edge Tests`.findings("func f(db: C) { try? T.all.execute(db) }").first?.message ?? ""
            #expect(message.contains("`f(db:)`"))
            #expect(message.contains("Fix:"))
        }
    }

    extension `Lint.Rule.SQL.Edge Tests`.Unit {
        @Test
        func `a transaction's run is an edge`() {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings(
                """
                struct Derivation: SQLite.Transaction {
                  func run(_ db: SQLite.Connection) throws { try Letter.Record.deletion.execute(db) }
                }
                """
            )
            #expect(findings.isEmpty)
        }

        @Test(arguments: ["SQL.Reading", "SQL.Writing"])
        func `the answer of a SQL interface is an edge`(kind: Swift::String) {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings(
                """
                extension Letters.Sent: \(kind) {
                  static func answer(_ asked: Input, _ connection: borrowing some SQL.Connection, in _: Void) throws {
                    try Letter.Record.sent.execute(connection)
                  }
                }
                """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `an answer builds no statement, and no other function of an interface is an edge`() {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings(
                """
                extension Letters.Sent: SQL.Reading {
                  static func answer(_ asked: Input, _ connection: borrowing some SQL.Connection, in _: Void) throws -> [Letter] {
                    try Letter.Record.all.where { $0.isSent }.fetch.all(connection)
                  }
                  static func rows(_ connection: borrowing some SQL.Connection) throws -> [Letter] {
                    try Letter.Record.sent.fetch.all(connection)
                  }
                }
                """
            )
            #expect(findings.count == 2)
        }

        @Test
        func `run that is not a transaction's is not an edge`() {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings(
                """
                struct Derivation: FetchKeyRequest {
                  func run(_ db: SQLite.Connection) throws { try Letter.Record.deletion.execute(db) }
                }
                """
            )
            #expect(findings.count == 1)
        }

        @Test(arguments: [
            "try Letter.Record.where { $0.isPending }.fetchAll(db)",
            "try Letter.Record.insert { letter }.execute(db)",
            "try Letter.Record.order(by: \\.received).select(\\.id).fetchAll(db)",
            "try Letter.Record.find(id).update { $0.read = true }.execute(db)",
        ])
        func `a statement built at an edge fires`(call: Swift::String) {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings(
                "func load(_ database: SQLite.Database) throws { try database.write { db in \(call) } }"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("built here") == true)
        }

        @Test(arguments: [
            "try Letter.Record.pending.fetchAll(db)",
            "try Letter.Record.find(id).fetchOne(db)",
            "try Letter.Record.all.fetchAll(db)",
            "try Library.listed(query).fetchAll(db)",
        ])
        func `a named statement at an edge is clean`(call: Swift::String) {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings(
                "func load(_ database: SQLite.Database) throws { try database.read { db in \(call) } }"
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule.SQL.Edge Tests`.`Edge Case` {
        @Test
        func `a function declared inside a read closure is still at the edge`() {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings(
                """
                func load(_ database: SQLite.Database) async throws -> Int {
                  try await database.read { db in
                    func count() throws -> Int { try Letter.all.fetchCount(db) }
                    return try count()
                  }
                }
                """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a closure passed to another call is not an edge`() {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings(
                """
                func load(_ db: SQLite.Connection) throws -> [Int] {
                  try ids.map { try Letter.find($0).fetchOne(db) }
                }
                """
            )
            #expect(findings.count == 1)
        }

        @Test
        func `fetch that is not a request's is not an edge`() {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings(
                """
                struct Listing {
                  static func fetch(_ db: SQLite.Connection) throws -> [Letter] { try Letter.all.fetchAll(db) }
                }
                """
            )
            #expect(findings.count == 1)
        }

        @Test
        func `free function calls named like executions do not fire`() {
            #expect(`Lint.Rule.SQL.Edge Tests`.findings("func f() { execute(plan) }").isEmpty)
        }

        @Test(arguments: [
            "process.execute()",
            "executor.execute(job)",
            "self.executor.execute(job)",
            "queue.execute(job, priority: .high)",
        ])
        func `an execute that runs no SQL does not fire`(call: Swift::String) {
            #expect(`Lint.Rule.SQL.Edge Tests`.findings("func f(_ db: SQLite.Connection) throws { try \(call) }").isEmpty)
        }

        @Test(arguments: [
            "try Letter.all.execute(db)",
            "try X.statement.execute(db)",
            "try statement.execute(db)",
            "try deletion.execute(connection)",
            "try Item.fetchAll(db, sql: text)",
        ])
        func `an execution of a statement or on a connection fires`(call: Swift::String) {
            #expect(`Lint.Rule.SQL.Edge Tests`.findings("func f(_ db: SQLite.Connection) throws { \(call) }").count == 1)
        }

        @Test
        func `the message promises only the edges the rule exempts`() {
            let message = `Lint.Rule.SQL.Edge Tests`.findings("func f(db: C) { try? T.all.execute(db) }").first?.message ?? ""
            #expect(!message.contains("reducer"))
            #expect(message.contains("Transaction"))
        }
    }

    extension `Lint.Rule.SQL.Edge Tests`.Unit {
        @Test(arguments: [
            "Sources/Almanac Schema/Schema+Sync.swift",
            "Tests/Almanac Tests/Letter.Tests.swift",
            "Hosts/Almanac/App.swift",
        ])
        func `schema targets, tests and hosts are inapplicable`(file: Swift::String) {
            let observation = Lint.Rule.`sql edge`.observe(
                Lint.Source.parsed(from: "import SQL; func f(_ db: C) throws { try T.all.execute(db) }", file: Lint.Source.Name(file)),
                .warning
            )
            #expect(observation.findings.isEmpty)
            #expect(observation.applicability == .inapplicable)
        }

        @Test
        func `an executable target is an edge`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Sources/db/main.swift": "print(1)",
                "Sources/db/Command.swift": "import SQL; func run(_ db: C) throws { try T.all.execute(db) }",
            ])
            let observation = Lint.Rule.`sql edge`.observe(fixture.parsed("Sources/db/Command.swift"), .warning)
            #expect(observation.findings.isEmpty)
            #expect(observation.applicability == .inapplicable)
        }

        @Test(arguments: [
            "Letter.swift",
            "Library/Letter.swift",
            "Sources/Almanac/Tests/Letter.swift",
            "Sources/Almanac/Hosts/Letter.swift",
            "TestsKit/Letter.swift",
            "Sources/Schema/Letter.swift",
            "Sources/Almanac Schemas/Letter.swift",
        ])
        func `near miss: every other path fires, a bare filename too`(file: Swift::String) {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings("func f(_ db: C) throws { try T.all.execute(db) }", file: file)
            #expect(findings.count == 1, "\(file)")
        }
    }

    extension `Lint.Rule.SQL.Edge Tests`.Unit {
        @Test(arguments: ["all", "one", "count"])
        func `each call through swift-sql's fetch view in a query function fires`(call: Swift::String) {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings(
                """
                extension Letter {
                  static func pending(_ db: SQLite.Connection) throws {
                    _ = try Letter.where(\\.isPending).fetch.\(call)(db)
                  }
                }
                """
            )
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`fetch.\(call)` runs inside `Letter.pending(_:)`") == true)
        }

        @Test(arguments: [
            "try Letter.Record.where { $0.isPending }.fetch.all(db)",
            "try Letter.Record.order(by: \\.received).select(\\.id).fetch.one(db)",
        ])
        func `a statement built at an edge and run through the fetch view fires`(call: Swift::String) {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings(
                "func load(_ database: SQLite.Database) throws { try database.write { db in \(call) } }"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("built here") == true)
        }

        @Test(arguments: ["try statement.fetch.count(db)", "try X.statement.fetch.all(connection)"])
        func `the fetch view on a connection or a statement fires`(call: Swift::String) {
            #expect(`Lint.Rule.SQL.Edge Tests`.findings("func f(_ db: SQLite.Connection) throws { \(call) }").count == 1)
        }

        @Test(arguments: ["try Letter.Record.pending.fetch.all(db)", "try Letter.Record.find(id).fetch.one(db)"])
        func `a named statement read through the fetch view at an edge is clean`(call: Swift::String) {
            let findings = `Lint.Rule.SQL.Edge Tests`.findings(
                "func load(_ database: SQLite.Database) throws { try database.read { db in \(call) } }"
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule.SQL.Edge Tests`.`Edge Case` {
        @Test(arguments: ["try cache.all(db)", "try queue.fetch.all(job)", "try loader.prefetch.all(db)"])
        func `an all, one or count that is not swift-sql's fetch view does not fire`(call: Swift::String) {
            #expect(`Lint.Rule.SQL.Edge Tests`.findings("func f(_ db: SQLite.Connection) throws { \(call) }").isEmpty)
        }
    }

    extension `Lint.Rule.SQL.Edge Tests`.`Edge Case` {
        @Test
        func `a file that imports no SQL module is not checked`() {
            let source = "func send(_ request: Request) async throws { _ = try await Transport.client.execute(request) }"
            let parsed = Lint.Source.parsed(from: source, file: "Sources/App Network/Send.swift")
            #expect(Lint.Rule.`sql edge`.observe(parsed, .warning).findings.isEmpty)
            let sql = Guidance.Condition<Lint.Place>.sql
            #expect(["SQL", "Acme_Books_SQL", "ISO_9075_Call_Level_Interface"].allSatisfy { sql(Lint.Place("A.swift", imports: [$0])) })
            #expect(!sql(Lint.Place("A.swift", imports: ["AsyncHTTPClient"])))
        }

        @Test
        func `an import of a SQL module is seen in every form, and inside a compilation condition`() {
            let call = "func f(_ db: SQLite.Connection) throws { try Letter.where(\\.isPending).fetchAll(db) }"
            for imported in ["@_exported import SQL", "public import struct SQLite.Connection", "#if canImport(SQLite)\nimport Feed_SQLite\n#endif"] {
                let parsed = Lint.Source.parsed(from: imported + "\n" + call, file: "Sources/Almanac SQLite/Letter+SQLite.swift")
                #expect(Lint.Rule.`sql edge`.observe(parsed, .warning).findings.count == 1, "\(imported)")
            }
        }
    }

    extension `Lint.Rule.SQL.Edge Tests`.`Edge Case` {
        @Test(arguments: [
            "_ = try await HTTPClient.shared.execute(request, timeout: .seconds(1))",
            "_ = try await HTTPClient.shared.execute(request, deadline: deadline, logger: logger)",
            "Transport.client.execute(request) { response in handle(response) }",
        ])
        func `an HTTP client's execute in a file that also imports a SQL module does not fire`(call: Swift::String) {
            let source = "import AsyncHTTPClient; func send(_ request: Request) async throws { \(call) }"
            #expect(`Lint.Rule.SQL.Edge Tests`.findings(source).isEmpty)
        }
    }

    extension `Lint.Rule.SQL.Edge Tests`.Integration {
        @Test
        func `a disable next comment does not silence a finding`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Sources/Almanac SQLite/Run.swift": """
                import SQL
                func run(_ db: C) throws {
                  // swift-linter:disable:next sql edge
                  try T.all.execute(db)
                }
                """
            ])
            let observation = Lint.Rule.`sql edge`.observe(fixture.parsed("Sources/Almanac SQLite/Run.swift"), .warning)
            let finding = try #require(observation.findings.first)
            let parsed = fixture.parsed("Sources/Almanac SQLite/Run.swift")
            let suppression = Lint.Suppression.scan(tree: parsed.tree, converter: parsed.converter)
            #expect(suppression.suppresses(line: finding.location.line, rule: "sql edge"))
            #expect(
                !suppression.suppresses(line: finding.location.line, rule: "sql edge", sanctioned: Lint.Rule.`sql edge`.suppression)
            )
        }
    }
#endif
