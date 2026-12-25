#if Command
    internal import Rule

    extension Rule.Coverage {
        package enum Exception: Sendable, Hashable {
            case operand
            case returnsNever
            case takesNever
            case trapMessage
            case unboundedSlice
        }
    }

    extension Rule.Coverage.Exception {
        package var spelled: Swift.String {
            switch self {
            case .operand: "closure the compiler makes for the right-hand side of ||, && or ??"
            case .unboundedSlice: "closure the compiler makes for ... in an unbounded slice, which takes a type with no values"
            case .returnsNever: "returns Never, or is written inside what does"
            case .takesNever: "has a Never parameter, or is written inside what does"
            case .trapMessage: "message of a trap"
            }
        }
    }
#endif
