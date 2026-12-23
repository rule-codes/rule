#if Command
    import Rule

    extension Rule.Sweep.Expectations {
        struct Loss: Sendable, Hashable {
            var file: Swift.String
            var line: Swift.Int
            var kind: Kind
            var test: Swift.String
            var keys: [Check.Key]
        }
    }
#endif
