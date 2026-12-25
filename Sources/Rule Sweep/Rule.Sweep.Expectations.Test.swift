#if Command
    import Git
    import Rule

    extension Rule.Sweep.Expectations {
        struct Test: Sendable, Hashable {
            var name: Swift.String
            var file: Git::Git.Path
            var line: Swift.Int
            var isTest: Swift.Bool
            var modules: Swift.Set<Swift.String>
            var words: [Word]
            var names: Swift.Set<Swift.String>
            var locals: Swift.Set<Swift.String>
            var literals: Swift.Set<Word>
            var reach: Swift.Set<Swift.String>
            var checks: [Check]
            var arguments: [Check]
            var disabled: Swift.Int?
            var known: Swift.Int?
        }
    }
#endif
