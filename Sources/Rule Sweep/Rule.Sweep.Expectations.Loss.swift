#if Command
    import Git
    import Rule

    extension Rule.Sweep.Expectations {
        struct Loss: Sendable, Hashable {
            var file: Git::Git.Path
            var line: Swift.Int
            var kind: Kind
            var test: Swift.String
            var keys: [Check.Key]
        }
    }
#endif
