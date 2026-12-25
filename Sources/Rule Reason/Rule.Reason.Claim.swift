#if Command
    package import Rule

    extension Rule.Reason {
        package enum Claim: Swift.String, Sendable, CaseIterable {
            case safe
            case precondition
            case lock
            case atomic
            case immutable
            case owned
            case confined
            case synchronized
            case runtime
            case upstream
            case caller
            case unnoticeable
        }
    }

    extension Rule.Reason.Claim {
        package var spelled: Swift.String { rawValue }

        package static let traps: Swift.Set<Self> = [.safe, .precondition]
        package static let breaks: Swift.Set<Self> = [.unnoticeable]
        package static let waivers = Swift.Set(allCases).subtracting(traps).subtracting(breaks)
    }
#endif
