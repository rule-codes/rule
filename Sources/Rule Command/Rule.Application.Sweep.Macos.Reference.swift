#if Command
    import Rule

    extension Rule.Application.Sweep.Macos {
        package enum Reference: Equatable, Sendable {
            case main
            case named(Swift.String)
            case commit(Swift.String)
        }
    }
#endif
