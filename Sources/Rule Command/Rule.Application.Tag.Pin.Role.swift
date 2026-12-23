#if Command
    import Rule

    extension Rule.Application.Tag.Pin {
        enum Role: Swift.String, Swift.Sendable, Swift.Equatable {
            case row
            case released
            case outside
        }
    }
#endif
