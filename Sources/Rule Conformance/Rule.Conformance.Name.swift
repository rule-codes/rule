#if Command
    internal import Rule

    extension Rule.Conformance {
        package enum Name: Sendable, Hashable, CaseIterable {
            case sendable
            case equatable
            case hashable
        }
    }

    extension Rule.Conformance.Name {
        package var spelled: Swift.String {
            switch self {
            case .sendable: "Sendable"
            case .equatable: "Equatable"
            case .hashable: "Hashable"
            }
        }

        var declaring: Swift.Set<Swift.String> {
            switch self {
            case .sendable: ["Sendable"]
            case .equatable: ["Equatable", "Hashable", "Comparable", "Strideable"]
            case .hashable: ["Hashable"]
            }
        }
    }
#endif
