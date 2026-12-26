#if Command
    internal import Rule

    extension Rule.Trap {
        struct Spot: Hashable {
            let kind: Kind
            let start: Swift.Int
            let end: Swift.Int
        }
    }
#endif
