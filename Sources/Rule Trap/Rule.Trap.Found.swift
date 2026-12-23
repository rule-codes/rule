#if Command
    package import Rule

    extension Rule.Trap {
        struct Found: Hashable {
            let kind: Kind
            let start: Swift.Int
            let end: Swift.Int
            let reason: Swift.String
            var callees: [Swift.String] = []
            var passed = false
            var stated = false
        }
    }
#endif
