public import Rule

extension Rule.Counted {
    public struct Closure: Sendable, Hashable {
        public let arity: Swift.Int
        public let result: Swift.String
    }
}
