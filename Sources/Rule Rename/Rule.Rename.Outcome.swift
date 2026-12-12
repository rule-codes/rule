public import Rule

extension Rule.Rename {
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
