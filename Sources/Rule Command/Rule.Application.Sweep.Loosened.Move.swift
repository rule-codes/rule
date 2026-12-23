#if Command
    import Rule

    extension Rule.Application.Sweep.Loosened {
        package struct Move: Sendable, Equatable {
            package let name: Swift.String
            package let owner: Swift.String
            package let was: Swift.String
            package let sha: Swift.String
        }
    }
#endif
