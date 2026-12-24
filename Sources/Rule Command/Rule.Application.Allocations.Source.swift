#if Command
    import Rule

    extension Rule.Application.Allocations {
        struct Source: Sendable, Hashable {
            let package: Swift.String
            let traits: [Swift.String]
            let support: [Swift.String]
            var locations: [Swift.String: Swift.String] = [:]
            let checkout: Swift.String?
            var location: Swift.String?
        }
    }
#endif
