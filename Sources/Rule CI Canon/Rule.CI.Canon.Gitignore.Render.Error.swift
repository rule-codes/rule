#if Command
    import ASCII
    internal import Rule

    extension Rule.CI.Canon.Gitignore.Render {
        package enum Error: Swift.Error, Sendable, Equatable {
            case terminatorAbsent
            case capabilityBlockAbsent
        }
    }
#endif
