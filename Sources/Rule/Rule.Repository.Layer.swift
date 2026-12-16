extension Rule.Repository {
    public enum Layer: Swift.String, Swift.CaseIterable, Swift.Hashable, Swift.Sendable {
        case standard
        case retry
        case system
        case joined
        case kernel
    }
}
