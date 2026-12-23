#if Command
    internal import Rule

    extension Rule.Break {
        enum Piece: Sendable, Hashable {
            case text(Swift.String)
            case number
            case source(Swift.Range<Swift.Int>)
        }
    }
#endif
