#if Command
    internal import Rule

    extension Rule.Trap {
        struct Site: Hashable {
            let body: Swift.Int
            let spot: Spot
        }
    }
#endif
