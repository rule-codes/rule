package import Rule

extension Rule.Rename {
    package struct Outcome: Sendable {
        package let text: Swift.String
        package let applied: [Rule.Rename.Site]
        package let refused: [Rule.Rename.Refusal]

        package init(text: Swift.String, applied: [Rule.Rename.Site], refused: [Rule.Rename.Refusal]) {
            self.text = text
            self.applied = applied
            self.refused = refused
        }
    }
}
