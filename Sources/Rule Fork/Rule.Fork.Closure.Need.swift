public import Rule

extension Rule.Fork.Closure {
    public enum Need: Swift.String, Swift.Sendable, Swift.Hashable, Swift.CaseIterable {
        case library
        case tests
    }
}
