public import Rule

extension Rule.Counted {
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
