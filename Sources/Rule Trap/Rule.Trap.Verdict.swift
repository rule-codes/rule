#if Command
    internal import Rule

    extension Rule.Trap {
        struct Verdict {
            var safe: Swift.Bool
            var ways: [Swift.Set<Swift.String>] = []
            var causes: [Site] = []
        }
    }

    extension Rule.Trap.Verdict {
        mutating func take(_ more: [Rule.Trap.Site]) {
            for cause in more where causes.count < Rule.Trap.Listing.most && !causes.contains(cause) { causes.append(cause) }
        }
    }
#endif
