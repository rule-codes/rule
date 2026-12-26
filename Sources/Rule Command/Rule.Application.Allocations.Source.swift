#if Command
    import Rule
    import Rule_Counted

    extension Rule.Application.Allocations {
        struct Source: Sendable, Hashable {
            let package: Swift.String
            let traits: [Swift.String]
            let support: [Swift.String]
            var locations: [Swift.String: Swift.String] = [:]
            let checkout: Swift.String?
            var location: Swift.String?
            var hand: Swift.String? = nil
        }
    }

    extension Rule.Application.Allocations.Source {
        var identity: Swift.String { location.map(Rule::Rule.Counted.Scratch.identity(of:)) ?? package }
    }
#endif
