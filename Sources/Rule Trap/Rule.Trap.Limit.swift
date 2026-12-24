#if Command
    internal import Rule

    extension Rule.Trap {
        struct Limit: Hashable {
            var low = false
            var high = false
            var step = false
            var tested = false
        }
    }

    extension Rule.Trap.Limit {
        var untouched: Swift.Bool { !low && !high && !step && !tested }
    }
#endif
