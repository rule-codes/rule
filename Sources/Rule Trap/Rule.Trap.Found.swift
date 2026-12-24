#if Command
    package import Rule

    extension Rule.Trap {
        struct Found: Hashable {
            let kind: Kind
            let start: Swift.Int
            let end: Swift.Int
            var reason: Swift.String
            var callees: [Swift.String] = []
            var passed = false
            var stated = false
            var filled = false
            var shown: Swift.Set<Swift.String>?
            var given: [Swift.Set<Swift.String>?] = []
            var tested: Swift.Set<Swift.String> = []
            var receiver: Swift.String?
        }
    }
#endif
