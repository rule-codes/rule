public import Lint
internal import Linter_Rule_Scope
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
    "[shaped returning]: the rows of a statement with `returning` are sorted, filtered, cut or grouped in Swift, "
    + "in the same chain, in a `for … where`, or through the `let` they were read into. A statement with `returning` "
    + "has no order of its own. Fix: put the rows in order with the statement that selects them (an `order` and a "
    + "`limit` in the sub-select that the update reads), or keep the rows as the database returned them, and "
    + "group them with the statement that reads them afterwards."
