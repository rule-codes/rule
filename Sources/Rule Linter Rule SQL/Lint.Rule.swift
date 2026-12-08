public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {

    public static let `sql edge` = Lint.Rule(
        id: "sql edge",
        default: .warning,
        controls: [
            .init(
                id: "sql edge fetch inside a query function",
                source: """
                    import SQLite
                    extension Letter {
                      static func pending(_ db: SQLite.Connection) throws -> [Letter] {
                        try Letter.where(\\.isPending).fetchAll(db)
                      }
                    }
                    """,
                path: "Sources/Controls SQLite/Letter.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "sql edge fetch view inside a query function",
                source: """
                    import SQLite
                    extension Letter {
                      static func pending(_ db: SQLite.Connection) throws -> [Letter] {
                        try Letter.where(\\.isPending).fetch.all(db)
                      }
                    }
                    """,
                path: "Sources/Controls SQLite/LetterFetch.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "sql edge bare filename",
                source: """
                    import SQLite
                    func pending(_ db: SQLite.Connection) throws -> [Letter] { try Letter.pending.fetchAll(db) }
                    """,
                path: "Letter.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "sql edge execute that runs no statement",
                source: """
                    import SQLite
                    func run(_ db: SQLite.Connection) { process.execute(); executor.execute(job) }
                    """,
                path: "Sources/Controls SQLite/Run.swift",
                expectation: .clean
            ),
            .init(
                id: "sql edge execute in a file that imports no SQL module",
                source: """
                    import AsyncHTTPClient
                    func send(_ request: Request) async throws { _ = try await Transport.client.execute(request, deadline: .now()) }
                    """,
                path: "Sources/Controls Network/Send.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "sql edge fetch inside a read closure",
                source: """
                    import SQLite
                    extension Library {
                      static func sqlite(_ database: SQLite.Database) -> Self {
                        Self { try await database.read { db in try Letter.pending.fetchAll(db) } }
                      }
                    }
                    """,
                path: "Sources/Controls SQLite/Library.swift",
                expectation: .clean
            ),
            .init(
                id: "sql edge migration target",
                source: """
                    let v1 = Version { connection in try Schema.v1.execute(connection) }
                    """,
                path: "Sources/Controls Schema/V1.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.SQL.Edge.observe(source, severity: severity)
        }
    )
}

extension Lint.Rule {

    public static let `sql fragment` = Lint.Rule(
        id: "sql fragment",
        default: .warning,
        controls: [
            .init(
                id: "sql fragment whole statement",
                source: """
                    let latest = #sql("SELECT max(\\(Update.columns.day)) FROM \\(Update.self)", as: String?.self)
                    """,
                path: "Sources/Controls SQLite/Latest.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "sql fragment quoted identifier",
                source: """
                    let flagged = #sql(#""listed"."flagged""#, as: Bool.self)
                    """,
                path: "Sources/Controls SQLite/Flagged.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "sql fragment interpolated columns",
                source: """
                    let matches = #sql("harvest_matches(\\(Listed.columns.text), \\(search))", as: Bool.self)
                    """,
                path: "Sources/Controls SQLite/Matches.swift",
                expectation: .clean
            ),
            .init(
                id: "sql fragment schema target",
                source: """
                    let v1 = #sql("CREATE TABLE item (id INTEGER PRIMARY KEY)")
                    """,
                path: "Sources/Controls Schema/V1.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.SQL.Fragment.observe(source, severity: severity)
        }
    )
}

extension Lint.Rule {

    public static func `sql registry`(exceptions: Lint.SQL.Exceptions) -> Lint.Rule {
        Lint.Rule(
            id: "sql registry",
            default: .warning,
            controls: [
                .init(
                    id: "sql registry unlisted site",
                    source: """
                        extension Library {
                          func pending() -> SQLQueryExpression<Bool> { #sql("\\"pending\\"") }
                        }
                        """,
                    path: "Sources/Controls/SQLRegistry.swift",
                    expectation: .findings(1)
                ),
                .init(
                    id: "sql registry schema target",
                    source: """
                        enum Version1 {
                          static let table = #sql("CREATE TABLE item (id INTEGER PRIMARY KEY)")
                        }
                        """,
                    path: "Sources/Controls Schema/Version1.swift",
                    expectation: .clean,
                    applicability: .inapplicable
                ),
            ],
            observe: { source, severity in
                Lint.SQL.Registry(exceptions: exceptions).observe(source, severity: severity)
            }
        )
    }
}
