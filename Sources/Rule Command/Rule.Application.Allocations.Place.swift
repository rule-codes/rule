public import Rule_Model

extension Rule.Application.Allocations {
    /// A source line of an allocating call, ordered by file and then by line.
    struct Place: Hashable {
        let file: Swift.String
        let line: Swift.UInt64
    }
}

extension Rule.Application.Allocations.Place: Comparable {
    static func < (lhs: Self, rhs: Self) -> Swift.Bool {
        (lhs.file, lhs.line) < (rhs.file, rhs.line)
    }
}
