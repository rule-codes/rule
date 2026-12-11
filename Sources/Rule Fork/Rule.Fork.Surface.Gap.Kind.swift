public import Rule

extension Rule.Fork.Surface.Gap {
    public enum Kind: Swift.String, Swift.Sendable, Swift.Hashable {
        case missing
        case different
        case relationship
        case added
        case spi
    }
}
