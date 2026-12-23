#if Command
    import JSON
    import Rule

    extension Rule.Coverage.Export {
        struct File {
            var target: Swift.String
            var count: Swift.Int
            var covered: Swift.Int
            var executed: Swift.Set<Swift.Int>
        }
    }

    extension Rule.Coverage.Export.File {
        func merged(_ other: Self) -> Self {
            var (base, added) = covered >= other.covered ? (self, other) : (other, self)
            base.count = Swift.max(count, other.count)
            base.covered = Swift.min(base.count, base.covered + added.executed.subtracting(base.executed).count)
            base.executed.formUnion(added.executed)
            return base
        }
    }
#endif
