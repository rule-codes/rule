#if Command
    internal import SwiftSyntax

    internal enum Tier: CaseIterable {
        case setup
        case body
        case completion
        case other

    }

    extension Tier {
        var rank: Swift::Int {
            switch self {
            case .setup: return 0
            case .body: return 1
            case .completion: return 2
            case .other: return 0
            }
        }
    }
#endif
