public import Rule_Model

extension Rule.Counted {
    /// A parameter of a public declaration: its argument label (nil for `_`), its type as written without ownership
    /// specifiers, attributes and `inout`, whether it has a default value, in which case the call leaves it out, the
    /// function it takes, when it takes one, whether it is `inout`, so the call passes a variable made outside the
    /// count, and whether it is an `@autoclosure`, so the call passes a value of the function's result.
    public struct Parameter: Sendable, Hashable {
        public let label: Swift.String?
        public let type: Swift.String
        public let defaulted: Swift.Bool
        public let closure: Closure?
        public let isInout: Swift.Bool

        public init(label: Swift.String?, type: Swift.String, defaulted: Swift.Bool, closure: Closure? = nil, isInout: Swift.Bool = false) {
            self.label = label
            self.type = type
            self.defaulted = defaulted
            self.closure = closure
            self.isInout = isInout
        }
    }
}
