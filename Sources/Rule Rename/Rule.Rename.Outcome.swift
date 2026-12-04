public import Rule_Model

extension Rule.Rename {
    /// One file after a rename: its text, the sites that changed it and the sites it refused.
    public struct Outcome: Sendable {
        public let text: Swift.String
        public let applied: [Rule.Rename.Site]
        public let refused: [Rule.Rename.Refusal]

        public init(text: Swift.String, applied: [Rule.Rename.Site], refused: [Rule.Rename.Refusal]) {
            self.text = text
            self.applied = applied
            self.refused = refused
        }
    }
}
