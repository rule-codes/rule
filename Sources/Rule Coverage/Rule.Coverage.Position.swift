package import Rule

extension Rule.Coverage {
    package struct Position: Sendable, Hashable, Comparable {
        package let line: Swift.Int
        package let column: Swift.Int

        package init(line: Swift.Int, column: Swift.Int) {
            self.line = line
            self.column = column
        }
    }
}

extension Rule.Coverage.Position {
    package static func < (lhs: Rule.Coverage.Position, rhs: Rule.Coverage.Position) -> Swift.Bool {
        (lhs.line, lhs.column) < (rhs.line, rhs.column)
    }
}
