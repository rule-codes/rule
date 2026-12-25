#if Command
    internal import Rule

    extension Rule.Trap {
        struct Outcome {
            var absent = false
            var truth: Swift.Bool?
            var range: Interval?
            var key: Swift.String?
            var domain: Interval?
            var free: Swift.Set<Swift.String>?
            var facts: Swift.Set<Relation> = []
            var holds: Swift.Set<Relation>?
            var refuted: Swift.Set<Relation>?
        }
    }
#endif
