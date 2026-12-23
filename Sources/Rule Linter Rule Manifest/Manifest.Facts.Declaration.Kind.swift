#if Command
    extension Manifest.Facts.Declaration {
        package enum Kind: Sendable, Equatable {
            case type
            case alias
            case macro
        }
    }
#endif
