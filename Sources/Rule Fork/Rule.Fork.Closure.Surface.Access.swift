#if Command
    internal import Rule

    extension Rule.Fork.Closure.Surface {
        enum Access: Swift.Int {
            case hidden
            case plain
            case open
            case exported
        }
    }
#endif
