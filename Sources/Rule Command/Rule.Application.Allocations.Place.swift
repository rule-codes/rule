#if Command
    import Rule

    extension Rule.Application.Allocations {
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
#endif
