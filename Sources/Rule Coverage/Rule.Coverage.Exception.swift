#if Command
    internal import Rule

    extension Rule.Coverage {
        package enum Exception: Sendable, Hashable {
            case operand
            case returnsNever
            case takesNever
            case trapMessage
        }
    }

    extension Rule.Coverage.Exception {
        package var spelled: Swift.String {
            switch self {
            case .operand: "closure the compiler makes for the right-hand side of ||, && or ??"
            case .returnsNever: "returns Never, or is written inside what does"
            case .takesNever: "has a Never parameter, or is written inside what does"
            case .trapMessage: "message of a trap"
            }
        }
    }
#endif
