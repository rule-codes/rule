#if Command
    import Rule

    extension Rule.Application.Fork.Grew {
        package struct Row: Sendable, Equatable {
            package var repository: Swift.String
            package var matches: Swift.String
            package var latest: Swift.String
            package var upstream: Swift.String = ""
        }
    }
#endif
