public import Rule

extension Rule.Checkout {
    public enum Key: Swift.Sendable, Swift.Hashable, Swift.CaseIterable {
        case repository
        case folder
        case dependency
        case target
        case kind
        case leaf
        case inferred
        case store
        case read
        case own
        case reach
        case tested
    }
}
