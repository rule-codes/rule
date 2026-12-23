#if Command
    import Rule

    extension Rule.Readme.Contract {
        struct Declared: Sendable, Hashable {
            var name: Swift.String
            var requirements: [Requirement]
        }
    }
#endif
