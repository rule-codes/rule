import Rule
internal import SwiftParser
internal import SwiftSyntax

extension Rule.Coverage.Unrecordable {
    struct Position: Sendable, Comparable {
        let line: Swift.Int
        let column: Swift.Int

        static func < (lhs: Self, rhs: Self) -> Swift.Bool {
            (lhs.line, lhs.column) < (rhs.line, rhs.column)
        }
    }
}
