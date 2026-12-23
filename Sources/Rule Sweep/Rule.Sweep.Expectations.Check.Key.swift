#if Command
    import Rule

    extension Rule.Sweep.Expectations.Check {
        struct Key: Sendable, Hashable {
            var relation: Rule.Sweep.Expectations.Relation
            var subject: [Rule.Sweep.Expectations.Word]
            var expected: [Rule.Sweep.Expectations.Word]
        }
    }
#endif
