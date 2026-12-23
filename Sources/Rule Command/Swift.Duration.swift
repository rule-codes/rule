#if Command
    extension Swift.Duration {
        var milliseconds: Swift.Int {
            let (seconds, attoseconds) = components
            return Swift.Int(seconds) * 1000 + Swift.Int(attoseconds / 1_000_000_000_000_000)
        }
    }
#endif
