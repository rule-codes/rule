#if Command
    package import Rule

    extension Rule.Break {
        package enum Kind: Swift.Int, Sendable, Hashable, Comparable {
            case comparison
            case condition
            case result
            case call
            case body
        }
    }

    extension Rule.Break.Kind {
        package static func < (lhs: Rule.Break.Kind, rhs: Rule.Break.Kind) -> Swift.Bool { lhs.rawValue < rhs.rawValue }

        package var spelled: Swift.String {
            switch self {
            case .comparison: "comparison"
            case .condition: "condition"
            case .result: "result"
            case .call: "call"
            case .body: "body"
            }
        }
    }
#endif
