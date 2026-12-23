#if Command
    internal import Rule
    import Rule_CI_Canon

    extension Rule.CI.Command.Gitignore {
        package enum Action: Sendable, Equatable {
            case render(canon: String, target: String?)
        }
    }
#endif
