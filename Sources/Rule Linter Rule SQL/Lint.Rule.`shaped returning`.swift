public import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {

    public static let `shaped returning` = Lint.Rule(
        id: "shaped returning",
        default: .warning,
        controls: [
            .init(
                id: "shaped returning sorted after the statement",
                source: """
                    func lease(_ db: borrowing SQLite.Connection) throws -> [Item] {
                      let leased = try Item.where { $0.isFree }.update { $0.owner = 1 }.returning { $0 }.fetch.all(db)
                      return leased.sorted { $0.due < $1.due }
                    }
                    """,
                path: "Sources/Controls Store/Lease.swift",
                expectation: .clean
            ),
            .init(
                id: "shaped returning filtered after the statement",
                source: """
                    func lease(_ db: borrowing SQLite.Connection) throws -> [Item] {
                      let leased = try Item.where { $0.isFree }.update { $0.owner = 1 }.returning { $0 }.fetch.all(db)
                      return leased.filter { $0.isOpen }
                    }
                    """,
                path: "Sources/Controls Store/Lease.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "shaped returning filtered in a for where",
                source: """
                    func lease(_ db: borrowing SQLite.Connection) throws {
                      let leased = try Item.update { $0.owner = 1 }.returning { $0 }.fetch.all(db)
                      for item in leased where item.isOpen { print(item) }
                    }
                    """,
                path: "Sources/Controls Store/Lease.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "shaped returning cut after the statement",
                source: """
                    func lease(_ db: borrowing SQLite.Connection) throws -> [Item] {
                      let leased = try Item.where { $0.isFree }.update { $0.owner = 1 }.returning { $0 }.fetch.all(db)
                      return Swift.Array(leased.prefix(3))
                    }
                    """,
                path: "Sources/Controls Store/Lease.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "shaped returning sorted and then cut",
                source: """
                    func lease(_ db: borrowing SQLite.Connection) throws -> [Item] {
                      let leased = try Item.where { $0.isFree }.update { $0.owner = 1 }.returning { $0 }.fetch.all(db)
                      let ordered = leased.sorted { $0.due < $1.due }
                      return Swift.Array(ordered.prefix(3))
                    }
                    """,
                path: "Sources/Controls Store/Lease.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "shaped returning grouped by the standard library",
                source: """
                    func moved(_ db: borrowing SQLite.Connection) throws {
                      let rows = try Item.update { $0.owner = 1 }.returning { $0 }.fetch.all(db)
                      _ = Swift.Dictionary(grouping: rows, by: \\.kind)
                    }
                    """,
                path: "Sources/Controls Store/Moved.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "shaped returning used whole",
                source: """
                    func lease(_ db: borrowing SQLite.Connection) throws -> [Row] {
                      let leased = try Item.update { $0.owner = 1 }.returning { $0 }.fetch.all(db)
                      return leased.map(Row.init)
                    }
                    """,
                path: "Sources/Controls Store/Lease.swift",
                expectation: .clean
            ),
            .init(
                id: "shaped returning in a test file",
                source: """
                    let rows = try Item.update { $0.owner = 1 }.returning { $0 }.fetch.all(db).sorted { $0.due < $1.due }
                    """,
                path: "Tests/Controls Store Tests/Lease Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard !Lint.Scope.Target.isTest(source.path) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let findings = ReducedFetchVisitor(returning: true, in: source.tree).reducers.map { reducer in
                Lint.Scope.record(
                    at: reducer,
                    in: source,
                    severity: severity,
                    identifier: "shaped returning",
                    message: `shaped returning message`
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

package let `shaped returning message`: Swift::String =
    "[shaped returning]: the rows of a statement with `returning` are filtered, cut or grouped in Swift, which is work "
    + "for the database. It is seen in the same chain, in a `for … where`, and through the `let` they were read into, "
    + "also where the rows are sorted first. Fix: put the condition in the `where` of the statement, if it should change "
    + "only those rows. Otherwise filter, cut or group with a select in the same transaction, which for a `delete` "
    + "comes before it. Rows of `returning` have no defined order: sort them in Swift where an order is needed; the "
    + "sort is no finding. An `order` and a `limit` in the sub-select that the statement reads choose which rows are "
    + "changed, not the order in which they come back."
