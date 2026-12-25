#if Command
    internal import Rule

    extension Rule.Fork.Closure {
        package enum Standing: Swift.Sendable, Swift.Hashable {
            case forked(Swift.String)
            case wanted
            case unread
            case replaced(Swift.String)
            case removed
            case original
            case kept(Swift.String)
        }
    }
#endif
