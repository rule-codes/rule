public import Rule_Model

extension Rule.Counted {
    /// A parameter of a public declaration: its argument label (nil for `_`), its type as written without ownership
    /// specifiers and attributes, whether it has a default value, in which case the call leaves it out, and the
    /// function it takes, when it takes one.
    public struct Parameter: Sendable, Hashable {
        public let label: Swift.String?
        public let type: Swift.String
        public let defaulted: Swift.Bool
        public let closure: Closure?

        public init(label: Swift.String?, type: Swift.String, defaulted: Swift.Bool, closure: Closure? = nil) {
            self.label = label
            self.type = type
            self.defaulted = defaulted
            self.closure = closure
        }
    }
}
