public import Rule_Model

extension Rule.Counted {
    /// A parameter of a public declaration: its argument label (nil for `_`), its type as written, and whether it
    /// has a default value, in which case the call leaves it out.
    public struct Parameter: Sendable, Hashable {
        public let label: Swift.String?
        public let type: Swift.String
        public let defaulted: Swift.Bool

        public init(label: Swift.String?, type: Swift.String, defaulted: Swift.Bool) {
            self.label = label
            self.type = type
            self.defaulted = defaulted
        }
    }
}
