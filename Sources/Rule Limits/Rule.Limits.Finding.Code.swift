#if Command
    internal import Rule

    extension Rule.Limits.Finding {
        package enum Code: Swift.String, Hashable, Sendable, CaseIterable, CustomStringConvertible {
            case package = "T1"
            case test = "T2"
            case runaway = "T3"
            case symbol = "S1"
        }
    }

    extension Rule.Limits.Finding.Code {
        package var description: Swift.String { rawValue }
    }
#endif
