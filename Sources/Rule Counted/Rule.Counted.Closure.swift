public import Rule_Model

extension Rule.Counted {
    /// A parameter that takes a function: how many arguments it is called with and what it returns. The call passes
    /// a closure that captures nothing and returns a value made outside the count.
    public struct Closure: Sendable, Hashable {
        public let arity: Swift.Int
        /// Its result type as written; `Void` or `()` for none.
        public let result: Swift.String

        public init(arity: Swift.Int, result: Swift.String) {
            self.arity = arity
            self.result = result
        }
    }
}
