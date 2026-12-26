public import Rule

extension Rule.Checkout {
    public enum Leaf: Swift.String, Swift.Sendable, Swift.Hashable, Swift.CaseIterable {
        case root
        case app
        case film
        case other
    }
}
