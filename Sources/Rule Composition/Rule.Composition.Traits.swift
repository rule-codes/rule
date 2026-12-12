public import Rule

extension Rule.Composition {
    public enum Traits: Swift.Sendable {
        case declared
        case defaults
    }

    public enum Deprecations: Swift.Sendable {
        case stated
        case warnings
    }
}
