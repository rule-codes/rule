extension Rule.Source {
    public enum Kind: Swift.String, Swift.Sendable, Swift.Hashable, Swift.CaseIterable {
        case manifest
        case source
        case test
    }
}
