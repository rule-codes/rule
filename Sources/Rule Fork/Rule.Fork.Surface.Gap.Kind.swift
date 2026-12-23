#if Command
    internal import Rule

    extension Rule.Fork.Surface.Gap {
        package enum Kind: Swift.String, Swift.Sendable, Swift.Hashable {
            case missing
            case different
            case relationship
            case added
            case spi
        }
    }
#endif
