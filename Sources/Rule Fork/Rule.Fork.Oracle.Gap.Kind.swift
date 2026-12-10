public import Rule

extension Rule.Fork.Oracle.Gap {
    public enum Kind: Swift.String, Swift.Sendable, Swift.Hashable {
        case target
        case compile
        case test
        case run
    }
}
